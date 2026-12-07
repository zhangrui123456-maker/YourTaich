// 界面翻译引擎：监听 DOM，把宿主界面中的英文文本替换为中文；切回英文时逐一还原。
// 只改写文本节点和少数可见属性，不碰输入内容、教学正文、代码和可编辑区域。

import { EXACT, PATTERNS } from "./dict.js";

const ATTRS = ["placeholder", "data-placeholder", "title", "aria-label", "alt", "aria-description", "aria-placeholder"];
// 这些区域内是学习内容或用户输入，绝不翻译。
const SKIP_SELECTOR = [
	".lh-prose", ".lh-input", "[contenteditable]", "textarea", "input", "code", "pre", "kbd",
	"script", "style", "noscript", "template", ".katex", ".cm-editor", ".mermaid",
	"[data-lhzh-skip]", "[translate='no']",
].join(",");
const FIELD = "input, textarea, [contenteditable]";

const LOWER = new Map();
for (const k of Object.keys(EXACT)) { const l = k.toLowerCase(); if (!LOWER.has(l)) LOWER.set(l, EXACT[k]); }

const missLog = new Map(); // 未翻译文本 → 次数（用于导出、完善词典）

function norm(s) { return s.replace(/\s+/g, " ").trim(); }
function has(s) { return lookup(norm(s), 0) != null; }
function sub(s) { const r = lookup(norm(s), 0); return r == null ? s : r; }

function lookup(key, depth) {
	if (!key) return null;
	if (Object.prototype.hasOwnProperty.call(EXACT, key)) return EXACT[key];
	const low = LOWER.get(key.toLowerCase());
	if (low != null && /\s/.test(key)) return low;
	if (depth > 2) return null;
	for (const [re, rep] of PATTERNS) {
		const m = key.match(re);
		if (!m) continue;
		if (typeof rep === "function") {
			const r = rep(m, sub, has);
			if (r != null) return r;
		} else return key.replace(re, rep);
	}
	return null;
}

/** 翻译一段完整文本（保留首尾空白）；无法翻译返回 null。 */
export function translateText(raw) {
	if (!raw || !/[A-Za-z]/.test(raw)) return null;
	const m = /^(\s*)([\s\S]*?)(\s*)$/.exec(raw);
	const r = lookup(norm(m[2]), 0);
	if (r == null) {
		const k = norm(m[2]);
		if (missLog.size < 3000 && k.length > 1 && k.length < 300 && /[A-Za-z]{2}/.test(k)) missLog.set(k, (missLog.get(k) || 0) + 1);
		return null;
	}
	return m[1] + r + m[3];
}

export function getMisses() { return [...missLog.entries()].sort((a, b) => b[1] - a[1]).map(([k]) => k); }

export class Translator {
	constructor() {
		this.on = false;
		this.texts = new Map(); // Text → { orig, applied }  （Map 以便切回英文时遍历还原）
		this.attrs = new Map(); // Element → Map(attr → { orig, applied })
		this.observer = new MutationObserver((records) => this.onMutations(records));
		this.titleOrig = null;
	}

	start() {
		if (this.on) return;
		this.on = true;
		this.prevLang = document.documentElement.getAttribute("lang");
		document.documentElement.setAttribute("lang", "zh-CN");
		this.walk(document.body);
		this.translateTitle();
		this.observer.observe(document.documentElement, {
			subtree: true, childList: true, characterData: true,
			attributes: true, attributeFilter: ATTRS,
		});
	}

	stop() {
		if (!this.on) return;
		this.on = false;
		this.observer.disconnect();
		for (const [node, rec] of this.texts) if (node.data === rec.applied) node.data = rec.orig;
		for (const [el, map] of this.attrs) for (const [a, rec] of map) if (el.getAttribute(a) === rec.applied) el.setAttribute(a, rec.orig);
		this.texts.clear();
		this.attrs.clear();
		if (this.titleOrig != null && document.title === this.titleApplied) document.title = this.titleOrig;
		this.titleOrig = null;
		document.documentElement.setAttribute("lang", this.prevLang || "en");
	}

	skip(el) {
		return !el || (el.nodeType === 1 && el.closest(SKIP_SELECTOR) != null);
	}

	onMutations(records) {
		const parents = new Set();
		for (const r of records) {
			if (r.type === "characterData") {
				const p = r.target.parentElement;
				if (p && !this.skip(p)) parents.add(p);
			} else if (r.type === "childList") {
				if (r.target.nodeName === "TITLE") { this.translateTitle(); continue; }
				for (const n of r.addedNodes) {
					if (n.nodeType === 3) { const p = n.parentElement; if (p && !this.skip(p)) parents.add(p); }
					else if (n.nodeType === 1 && n.isConnected && !this.skip(n)) this.walk(n);
				}
				if (r.removedNodes.length && r.target.nodeType === 1 && !this.skip(r.target)) parents.add(r.target);
			} else if (r.type === "attributes") {
				const el = r.target;
				if (el.matches(FIELD) || !this.skip(el)) this.doAttr(el, r.attributeName);
			}
		}
		for (const p of parents) this.doElement(p);
		this.gc(records);
	}

	// 删除已脱离文档的节点记录，防止 Map 无限增长。
	gc(records) {
		if (++this.tick % 200 !== 0) return;
		for (const n of this.texts.keys()) if (!n.isConnected) this.texts.delete(n);
		for (const e of this.attrs.keys()) if (!e.isConnected) this.attrs.delete(e);
	}

	walk(root) {
		if (!root) return;
		if (root.nodeType === 1 && root.matches(FIELD)) { this.doAttrs(root); return; }
		if (this.skip(root)) return;
		if (root.nodeType === 1) this.doAttrs(root);
		const tw = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT, {
			acceptNode: (n) => {
				if (!n.matches(SKIP_SELECTOR)) return NodeFilter.FILTER_ACCEPT;
				if (n.matches(FIELD)) this.doAttrs(n); // 输入框只翻译占位符/提示，不碰内容
				return NodeFilter.FILTER_REJECT;
			},
		});
		const els = [root];
		for (let n = tw.nextNode(); n; n = tw.nextNode()) els.push(n);
		for (const el of els) {
			if (el !== root) this.doAttrs(el);
			this.doElement(el);
		}
	}

	/** 处理元素的直接文本子节点；多段文本（模板拼接）先尝试整体翻译。 */
	doElement(el) {
		if (!el.isConnected || el.nodeType !== 1) return;
		let texts = null, onlyText = true;
		for (const c of el.childNodes) {
			if (c.nodeType === 3) (texts || (texts = [])).push(c);
			else if (c.nodeType === 1) onlyText = false;
		}
		if (!texts) return;
		if (onlyText && texts.length > 1) {
			const origs = texts.map((t) => this.origOf(t));
			const joined = translateText(origs.join(""));
			if (joined != null) {
				texts.forEach((t, i) => this.setText(t, origs[i], i === 0 ? joined : ""));
				return;
			}
		}
		for (const t of texts) this.doText(t);
	}

	origOf(node) {
		const rec = this.texts.get(node);
		return rec && node.data === rec.applied ? rec.orig : node.data;
	}

	setText(node, orig, applied) {
		if (applied === orig) { this.texts.delete(node); return; }
		this.texts.set(node, { orig, applied });
		if (node.data !== applied) node.data = applied;
	}

	doText(node) {
		const rec = this.texts.get(node);
		if (rec && node.data === rec.applied) return;
		const orig = node.data;
		const tr = translateText(orig);
		if (tr != null && tr !== orig) this.setText(node, orig, tr);
		else this.texts.delete(node);
	}

	doAttrs(el) {
		if (!el.hasAttributes()) return;
		for (const a of ATTRS) if (el.hasAttribute(a)) this.doAttr(el, a);
	}

	doAttr(el, a) {
		const v = el.getAttribute(a);
		if (v == null) return;
		let map = this.attrs.get(el);
		const rec = map && map.get(a);
		if (rec && v === rec.applied) return;
		const tr = translateText(v);
		if (tr != null && tr !== v) {
			if (!map) this.attrs.set(el, (map = new Map()));
			map.set(a, { orig: v, applied: tr });
			el.setAttribute(a, tr);
		} else if (map) map.delete(a);
	}

	translateTitle() {
		const cur = document.title;
		if (cur === this.titleApplied) return;
		const tr = translateText(cur);
		if (tr != null) { this.titleOrig = cur; this.titleApplied = tr; document.title = tr; }
	}
}
Translator.prototype.tick = 0;
