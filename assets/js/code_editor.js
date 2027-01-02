// SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
//
// SPDX-License-Identifier: Apache-2.0

import { EditorView, keymap, lineNumbers, highlightActiveLine } from "@codemirror/view";
import { EditorState, Prec, StateEffect, StateField } from "@codemirror/state";
import {
  defaultKeymap,
  history,
  historyKeymap,
  indentWithTab,
  insertNewline,
} from "@codemirror/commands";
import {
  closeBrackets,
  closeBracketsKeymap,
  autocompletion,
  closeCompletion,
  completeFromList,
  pickedCompletion,
} from "@codemirror/autocomplete";
import {
  bracketMatching,
  syntaxHighlighting,
  HighlightStyle,
  LanguageSupport,
  StreamLanguage,
  ensureSyntaxTree,
} from "@codemirror/language";
import { parseMixed } from "@lezer/common";
import { Tag, tags } from "@lezer/highlight";
import { cssLanguage, cssCompletionSource } from "@codemirror/lang-css";
import { htmlLanguage } from "@codemirror/lang-html";
import { javascript } from "@codemirror/lang-javascript";
import { json, jsonParseLinter } from "@codemirror/lang-json";
import { lua } from "@codemirror/legacy-modes/mode/lua";
import { linter, lintGutter, setDiagnostics } from "@codemirror/lint";
import { elixir, elixirLanguage } from "codemirror-lang-elixir";

// LOADED ON DEMAND, NOT WITH THE ADMIN BUNDLE. CodeMirror and its grammars are the largest thing the
// admin could ship and they are wanted on two screens. This file is a separate esbuild entry,
// fetched by mishka_cms_core's `PbCodeEditor` hook (its `assets/js/pb_code_editor.js`) the first
// time a code box appears and never on the pages with none.
//
// It hangs itself on `window.PbCodeMirror` rather than exporting, because the loader injects it as a
// plain script tag: an ES module import would need the bundle format changed for everything.

// THERE IS NO HEEx GRAMMAR, ANYWHERE — not in CodeMirror, and not in a highlighter we could have
// used instead. HEEx is HTML with Elixir inside `{…}` and `<%= … %>`, so it is built here out of the
// two grammars that DO exist: lezer's HTML parser for the document, and Livebook's Elixir parser
// nested into the expressions through `parseMixed`.
//
// Mapping HEEx to plain `html` is the tempting shortcut and it is what shipped first. Tags and
// attributes come out right and every expression comes out as undifferentiated text — which on a
// page of components is most of the interesting part of the file.

// A REAL SCANNER, NOT A PATTERN. `{` inside a quoted attribute value does not open an expression and
// `}` inside a string does not close one, so this tracks quotes and depth the way the tokenizer on
// the server side does. `class={@a && "}"}` is the case that decides it: everything simpler cuts the
// expression at the brace inside the string and colours the rest of the line as Elixir.
export function expressionRanges(text, offset) {
  const ranges = [];
  let index = 0;

  while (index < text.length) {
    const opened = text.indexOf("{", index);
    if (opened < 0) break;

    const closed = closingBrace(text, opened + 1);
    if (closed < 0) break;

    // The braces themselves stay HTML — what is nested is the expression between them.
    if (closed > opened + 1) ranges.push({ from: offset + opened + 1, to: offset + closed });
    index = closed + 1;
  }

  return ranges;
}

function closingBrace(text, start) {
  let depth = 0;
  let index = start;

  while (index < text.length) {
    const char = text[index];

    if (char === '"' || char === "'") {
      index = endOfString(text, index + 1, char);
      continue;
    }

    if (char === "{") depth += 1;
    else if (char === "}" && depth === 0) return index;
    else if (char === "}") depth -= 1;

    index += 1;
  }

  return -1;
}

function endOfString(text, start, quote) {
  let index = start;

  while (index < text.length) {
    if (text[index] === "\\") index += 2;
    else if (text[index] === quote) return index + 1;
    else index += 1;
  }

  return index;
}

// Where an expression may appear: between tags, and as an attribute's value — `class={@x}` with no
// quotes is an UnquotedAttributeValue, `class="{@x}"` is an AttributeValue.
const EXPRESSION_HOSTS = ["Text", "AttributeValue", "UnquotedAttributeValue"];

const heexLanguage = htmlLanguage.configure(
  {
    wrap: parseMixed((node, input) => {
      if (!EXPRESSION_HOSTS.includes(node.name)) return null;

      const ranges = expressionRanges(input.read(node.from, node.to), node.from);
      if (!ranges.length) return null;

      return { parser: elixirLanguage.parser, overlay: ranges };
    }),
  },
  "heex",
);

// `heex` and `html` are the same document with different amounts of Elixir in it, so both get the
// mixed parser: an ordinary page with no expressions loses nothing by being read this way.
// THE ELEMENT CSS BOX IS A DECLARATION LIST, NOT A STYLESHEET. What the author writes is wrapped in
// `.pb-xxxxxxxx { … }` before it is served, so `color: red` at the top level is a declaration — but
// the CSS grammar's default top rule is `StyleSheet`, where the top level is where SELECTORS go.
//
// Everything downstream of that reads wrong. Typing `dire` there parses as a `TagName`, and
// `@codemirror/lang-css`'s completion answers the list it has for that position: HTML TAG NAMES.
// Property names are only offered inside a `Block` or `Styles` node, so `direction`, `display` and
// every other property could not be completed at the one place this box expects them.
//
// The grammar already has the rule for it. `Styles` is lezer-css's top rule for a declaration list —
// the same node `@media` bodies use — so parsing with it makes the box's contents mean what the
// compiler will make them mean, and the completion source needs no patching to follow.
const cssDeclarations = () => {
  const language = cssLanguage.configure({ top: "Styles" });

  return new LanguageSupport(language, language.data.of({ autocomplete: cssCompletionSource }));
};

// A TEXT WITH VALUES IN IT (`Order {{input.id}} is paid`): an email, a message, a request body.
// It is prose, so only a whole placeholder is coloured. The grammar of one is the server's: `{{`,
// spaces, a path of letters, digits, `_`, `.` and `-`, spaces, `}}`.
const valueTag = Tag.define();

const template = StreamLanguage.define({
  name: "template",
  token(stream) {
    if (stream.match(/^\{\{[ \t]*[\w.-]+[ \t]*\}\}/)) return "value";

    stream.next();
    stream.eatWhile(/[^{]/);
    return null;
  },
  tokenTable: { value: valueTag },
});

// The box's words read as words: the page's own font, not a code font.
const proseTheme = EditorView.theme({
  ".cm-scroller": { fontFamily: "inherit" },
  ".cm-content": { fontFamily: "inherit" },
});

// Writes a picked value at `from` and closes the braces once: `}}` already there is kept, a single
// `}` gets its second, and none gets both. The rest of a half-typed path is replaced only inside
// braces that are already closed, so a value put before a word does not eat the word.
function writeValue(view, completion, from, to) {
  const { state } = view;
  const line = state.doc.lineAt(to);
  const [, tail, space, braces] = line.text
    .slice(to - line.from)
    .match(/^([\w.-]*)([ \t]*)(\}{0,2})/);
  const end = braces ? to + tail.length : to;
  const padding = state.sliceDoc(from - 1, from) === " " ? " " : "";
  const label = completion.label;
  const changes = [{ from, to: end, insert: braces ? label : `${label}${padding}}}` }];

  if (braces === "}") changes.push({ from: end + space.length + 1, insert: "}" });

  view.dispatch({
    changes,
    selection: { anchor: from + label.length + (braces ? space : padding).length + 2 },
    annotations: pickedCompletion.of(completion),
    userEvent: "input.complete",
    scrollIntoView: true,
  });
}

// The field's values, offered only after an open `{{`.
function valueCompletions(completions) {
  const options = completions.map((completion) => ({ ...completion, apply: writeValue }));

  return (context) => {
    const opened = context.matchBefore(/\{\{[ \t]*[\w.-]*/);
    if (!opened) return null;

    const from = opened.from + opened.text.match(/^\{\{[ \t]*/)[0].length;

    return { from, options, validFor: /^[\w.-]*$/ };
  };
}

const LANGUAGES = {
  css: () => cssDeclarations(),
  html: () => heexLanguage,
  heex: () => heexLanguage,
  elixir: () => elixir(),
  js: () => javascript(),
  javascript: () => javascript(),
  json: () => json(),
  // No lezer grammar exists for Lua, so the box reads it through CodeMirror's stream parser. The
  // Automation script step passes `code: "lua"`.
  lua: () => StreamLanguage.define(lua),
  template: () => template,
};

const theme = EditorView.theme(
  {
    // FULL HEIGHT, SO CODEMIRROR OWNS THE SCROLLING. Left to size itself it grows to its content and
    // the wrapper around it scrolls instead — which means the gutter scrolls away with the text, and
    // the scrollbar being styled below is not the one the reader sees.
    "&": {
      backgroundColor: "transparent",
      color: "#c9c7d1",
      fontSize: "11.5px",
      height: "100%",
    },
    ".cm-content": {
      fontFamily: "'Space Grotesk', ui-monospace, monospace",
      padding: "10px 0",
      caretColor: "#c8a2ff",
    },
    // READABLE, then quiet — in that order. These were `#56545e`, which is 2.4:1 against the pane
    // and effectively invisible: the line numbers were there, and you could not read one. A gutter
    // is meant to sit behind the code, but a number nobody can read is not restraint, it is a
    // missing feature. `#8b8995` measures 5.3:1 and still reads as the dimmer column, and the
    // active line takes the code's own colour so the row you are on is the bright one.
    ".cm-gutters": {
      backgroundColor: "transparent",
      border: "none",
      color: "#8b8995",
      fontSize: "10.5px",
    },
    ".cm-activeLine": { backgroundColor: "rgba(255,255,255,.03)" },
    ".cm-activeLineGutter": { backgroundColor: "transparent", color: "#c9c7d1" },
    ".cm-cursor": { borderLeftColor: "#c8a2ff" },
    "&.cm-focused": { outline: "none" },
    ".cm-selectionBackground, ::selection": { backgroundColor: "#312d3d" },
    ".cm-tooltip": { backgroundColor: "#221f27", border: "1px solid #3b3746" },
    // THE BAR ARRIVES WITH THE POINTER, not with the content. A native scrollbar on a dark panel is
    // a light grey slab that sits there being the brightest thing on a screen made of code; this is
    // the panel's own border colour, invisible until somebody is actually pointing at the pane.
    // Both spellings, because Firefox has never implemented the pseudo-elements and WebKit has
    // never implemented `scrollbar-color`.
    ".cm-scroller": {
      overflow: "auto",
      scrollbarWidth: "thin",
      scrollbarColor: "transparent transparent",
    },
    "&:hover .cm-scroller": { scrollbarColor: "#3b3746 transparent" },
    ".cm-scroller::-webkit-scrollbar": { width: "8px", height: "8px" },
    ".cm-scroller::-webkit-scrollbar-track": { backgroundColor: "transparent" },
    ".cm-scroller::-webkit-scrollbar-corner": { backgroundColor: "transparent" },
    ".cm-scroller::-webkit-scrollbar-thumb": {
      backgroundColor: "transparent",
      borderRadius: "8px",
    },
    "&:hover .cm-scroller::-webkit-scrollbar-thumb": { backgroundColor: "#3b3746" },
    "&:hover .cm-scroller::-webkit-scrollbar-thumb:hover": { backgroundColor: "#56545e" },
  },
  { dark: true },
);

// The drawer's own palette, so the editor does not arrive wearing somebody else's colour scheme.
const highlight = HighlightStyle.define([
  { tag: tags.keyword, color: "#c8a2ff" },
  { tag: [tags.atom, tags.bool, tags.number], color: "#e6c477" },
  { tag: [tags.string, tags.special(tags.string)], color: "#8ee0b8" },
  { tag: tags.comment, color: "#8b8995", fontStyle: "italic" },
  { tag: [tags.tagName, tags.angleBracket], color: "#8ee0b8" },
  { tag: tags.attributeName, color: "#c8a2ff" },
  { tag: [tags.propertyName, tags.definition(tags.propertyName)], color: "#c8a2ff" },
  { tag: [tags.function(tags.variableName), tags.labelName], color: "#8ee0b8" },
  { tag: [tags.variableName, tags.definition(tags.variableName)], color: "#c9c7d1" },
  { tag: tags.operator, color: "#a3a1ad" },
  { tag: valueTag, color: "#eadcff", backgroundColor: "#3b3157", borderRadius: "3px" },
]);

// THE LIGHT PANE. A box on a white card (an editor kind's Code view, `data-theme="light"` on the
// hook's element) cannot wear the drawer's colours: its pale text reads as nothing on white. The same
// roles, darkened until each one reads against white.
const lightTheme = EditorView.theme({
  "&": { backgroundColor: "transparent", color: "#23221e", fontSize: "12px", height: "100%" },
  ".cm-content": {
    fontFamily: "'JetBrains Mono', ui-monospace, monospace",
    padding: "10px 0",
    caretColor: "#5b57d6",
  },
  ".cm-gutters": {
    backgroundColor: "transparent",
    border: "none",
    color: "#6d6a63",
    fontSize: "11px",
  },
  ".cm-activeLine": { backgroundColor: "rgba(30,28,24,.035)" },
  ".cm-activeLineGutter": { backgroundColor: "transparent", color: "#23221e" },
  ".cm-cursor": { borderLeftColor: "#5b57d6" },
  "&.cm-focused": { outline: "none" },
  ".cm-selectionBackground, ::selection": { backgroundColor: "#e4e1f6" },
  ".cm-tooltip": { backgroundColor: "#ffffff", border: "1px solid #e6e4de" },
  ".cm-scroller": { overflow: "auto" },
});

const lightHighlight = HighlightStyle.define([
  { tag: tags.keyword, color: "#6b3fc4" },
  { tag: [tags.atom, tags.bool, tags.number], color: "#8a5514" },
  { tag: [tags.string, tags.special(tags.string)], color: "#1d6b45" },
  { tag: tags.comment, color: "#6d6a63", fontStyle: "italic" },
  { tag: [tags.tagName, tags.angleBracket], color: "#1d6b45" },
  { tag: tags.attributeName, color: "#6b3fc4" },
  { tag: [tags.propertyName, tags.definition(tags.propertyName)], color: "#5b3fb0" },
  { tag: [tags.function(tags.variableName), tags.labelName], color: "#1d6b45" },
  { tag: [tags.variableName, tags.definition(tags.variableName)], color: "#23221e" },
  { tag: tags.operator, color: "#55534d" },
  { tag: valueTag, color: "#4a2a96", backgroundColor: "#ece6fb", borderRadius: "3px" },
]);

export function languageOf(name) {
  const build = LANGUAGES[name];
  return build ? [build()] : [];
}

// THE SERVER'S FINDINGS AS LINT MARKS. A box whose hook was handed `data-marks` gets a lint gutter,
// and each `{line, message, severity, column, end_column}` is a mark: a dot in the gutter, the text
// underlined, the message (as text, never HTML) on hover. `severity` is "warning" or, for anything
// else, "error". `column` and `end_column` count from 1 in UTF-16 units of the line, the second being
// the first one after the mark; without both the whole line is marked. An answer may arrive for a
// text that has changed since, so a line past the end is the last line, and a range past the end of
// its line is cut there.
export function diagnosticsOf(doc, marks) {
  return (marks || [])
    .filter((mark) => mark && mark.message)
    .map((mark) => {
      const number = Math.min(Math.max(Math.trunc(Number(mark.line)) || 1, 1), doc.lines);
      const severity = mark.severity === "warning" ? "warning" : "error";

      return { ...rangeOf(doc.line(number), mark), severity, message: String(mark.message) };
    });
}

function rangeOf(line, { column, end_column: endColumn }) {
  const at = (number) =>
    Math.min(line.from + Math.max(Math.trunc(Number(number)) - 1, 0), line.to);
  const from = at(column);
  const to = at(endColumn);

  // A missing column is NaN, which is never less than anything.
  return from < to ? { from, to } : { from: line.from, to: line.to };
}

// A JSON BOX SAYS WHERE IT IS BROKEN, while it is typed. `JSON.parse` (the package's own linter)
// says whether it is; the grammar's first error node says on which line, because the browser's
// message often names no place.
const BROKEN_JSON =
  "This is not valid JSON. Look on this line and the one before it for a missing or extra comma, quote or bracket.";

export function jsonMarks(view) {
  const { state } = view;
  const text = state.doc.toString();
  if (!text.trim()) return [];

  const [failed] = jsonParseLinter()(view);
  if (!failed) return [];

  const at = Math.min(errorNodeAt(state) ?? failed.from, text.trimEnd().length);

  return diagnosticsOf(state.doc, [{ line: state.doc.lineAt(at).number, message: BROKEN_JSON }]);
}

function errorNodeAt(state) {
  let at = null;

  ensureSyntaxTree(state, state.doc.length, 1000)?.iterate({
    enter: (node) => {
      if (at === null && node.type.isError) at = node.from;
      return at === null;
    },
  });

  return at;
}

// A linter replaces every diagnostic each time it runs, so a JSON box keeps the server's marks
// beside it, moved along with the text, and hands both back.
const serverMarksSet = StateEffect.define();

const serverMarks = StateField.define({
  create: () => [],
  update(marks, transaction) {
    for (const effect of transaction.effects) if (effect.is(serverMarksSet)) return effect.value;
    if (!transaction.docChanged) return marks;

    return marks.map((mark) => ({
      ...mark,
      from: transaction.changes.mapPos(mark.from),
      to: transaction.changes.mapPos(mark.to),
    }));
  },
});

function jsonChecks() {
  return [
    serverMarks,
    lintGutter(),
    linter((view) => [...view.state.field(serverMarks), ...jsonMarks(view)]),
  ];
}

export function setMarks(view, marks) {
  const sent = diagnosticsOf(view.state.doc, marks);

  if (view.state.field(serverMarks, false) === undefined) {
    view.dispatch(setDiagnostics(view.state, sent));
    return;
  }

  view.dispatch(setDiagnostics(view.state, [...sent, ...jsonMarks(view)]), {
    effects: serverMarksSet.of(sent),
  });
}

// "Show it" on a finding: the editor inside `host` chooses line `number` (the last line when past
// the end) and scrolls to it. False when `host` holds no editor, so the caller can fall back to the
// plain textarea.
export function goToLine(host, number) {
  const dom = host && host.querySelector(".cm-editor");
  const view = dom && EditorView.findFromDOM(dom);
  if (!view || !(Number(number) >= 1)) return false;

  const line = view.state.doc.line(Math.min(Number(number), view.state.doc.lines));

  view.dispatch({ selection: { anchor: line.from, head: line.to }, scrollIntoView: true });
  view.focus();
  return true;
}

// THE FIELD'S OWN WORDS, NEXT TO THE LANGUAGE'S. A field may hand its box a list of completions
// (`[{label, type, detail, info}]`, the hook's `completions` option): the Automation script step
// hands what a script may call. They are added as language data, so `autocompletion()` asks them
// together with whatever source the language brings — CSS properties and Elixir words stay offered
// — and a box handed none adds nothing. A `template` box offers them only inside `{{ }}`.
function fieldCompletions(completions, language) {
  if (!Array.isArray(completions) || completions.length === 0) return [];

  const source =
    language === "template" ? valueCompletions(completions) : completeFromList(completions);

  return [EditorState.languageData.of(() => [{ autocomplete: source }])];
}

// A box shown as a popover (full screen) is closed by the browser itself on Escape, but the key
// would go on to the window around the box and close something there too. So it stops here and is
// not prevented. A browser without popovers cannot read the selector, and has none to close.
const popoverEscape = Prec.high(
  EditorView.domEventHandlers({
    keydown(event, view) {
      if (
        event.key === "Escape" &&
        "popover" in HTMLElement.prototype &&
        view.dom.closest(":popover-open")
      ) {
        event.stopPropagation();
      }

      return false;
    },
  }),
);

// What a screen reader says the box is, from the field's own label and note.
function nameOf({ label, describedBy }) {
  return {
    ...(label ? { "aria-label": label } : {}),
    ...(describedBy ? { "aria-describedby": describedBy } : {}),
  };
}

// What makes a box look and act like code, which a text with values is not: line numbers, bracket
// pairs, and Tab and Enter that indent.
function codeRules() {
  return [
    lineNumbers(),
    bracketMatching(),
    closeBrackets(),
    highlightActiveLine(),
    keymap.of([...closeBracketsKeymap, ...defaultKeymap, ...historyKeymap, indentWithTab]),
  ];
}

// A text: Enter is a new line, Tab leaves the box, and the browser checks the spelling.
function proseRules() {
  return [
    Prec.high(proseTheme),
    EditorView.contentAttributes.of({ spellcheck: "true" }),
    keymap.of([{ key: "Enter", run: insertNewline }, ...defaultKeymap, ...historyKeymap]),
  ];
}

export function extensionsFor(name, onChange, options = {}) {
  return [
    // FIRST, so it beats the default binding for the same chord. `Mod-` is ⌘ on a Mac and Ctrl
    // everywhere else, which CodeMirror resolves for us.
    keymap.of([
      // Escape that closes the list of completions goes no further: the same press would close the
      // window around the box.
      { key: "Escape", run: closeCompletion, stopPropagation: true },
      {
        key: "Mod-Enter",
        run: () => {
          if (!options.onSubmit) return false;
          options.onSubmit();
          return true;
        },
      },
    ]),
    popoverEscape,
    history(),
    autocompletion(),
    ...(name === "template" ? proseRules() : codeRules()),
    ...(options.theme === "light"
      ? [syntaxHighlighting(lightHighlight), lightTheme]
      : [syntaxHighlighting(highlight), theme]),
    EditorView.cspNonce.of(cspNonce()),
    EditorView.contentAttributes.of(nameOf(options)),
    EditorView.lineWrapping,
    EditorState.readOnly.of(!!options.readOnly),
    ...(options.marks && name !== "json" ? [lintGutter()] : []),
    ...(name === "json" ? jsonChecks() : []),
    ...languageOf(name),
    ...fieldCompletions(options.completions, name),
    EditorView.updateListener.of((update) => {
      if (update.docChanged) onChange(update.state.doc.toString());
    }),
  ];
}

// THE EDITOR BRINGS ITS OWN STYLESHEET, AND THE PAGE HAS A POLICY ABOUT THOSE. CodeMirror has no
// CSS file: it builds one `<style>` element at runtime and puts it in `document.head`, which is
// exactly what `style-src-elem` governs. This admin serves a nonce and no `'unsafe-inline'`, so an
// unmarked element is refused — and CodeMirror refused is not a plain textarea, it is a live editor
// with none of its layout: the gutter stacks above the code instead of beside it, `white-space`
// falls back to `normal` so indentation and line breaks collapse, and nothing reports why. The
// textarea is already hidden by then, and the hook's "Editor did not load" notice does not fire
// because the bundle loaded perfectly.
//
// `EditorView.cspNonce` is the library's own answer and it is one facet. It replaces having the
// layout patch `document.createElement` for the whole page, which only ever covered the two screens
// that asked for the in-browser Tailwind JIT and left every other code field in the admin —
// JS hooks, stylesheets, a resource with `extra %{code: …}` — unstyled.
//
// Read back off a script the server already marked. Browsers blank the nonce CONTENT attribute so a
// CSS attribute selector cannot exfiltrate it, and keep the IDL property readable by scripts in the
// same document; that asymmetry is the intended way to do this.
function cspNonce() {
  for (const script of document.scripts) if (script.nonce) return script.nonce;

  return "";
}

window.PbCodeMirror = {
  create(parent, doc, language, onChange, options = {}) {
    // The hook's element, which holds `parent`, carries `data-label` and `data-described-by`.
    const { label, describedBy } = parent.parentElement?.dataset ?? {};
    const extensions = extensionsFor(language, onChange, { ...options, label, describedBy });
    const view = new EditorView({ parent, state: EditorState.create({ doc, extensions }) });

    if (options.marks) setMarks(view, options.marks);

    return view;
  },
  setMarks,
  goToLine,
};
