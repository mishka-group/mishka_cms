// SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
//
// SPDX-License-Identifier: Apache-2.0

import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import { describe, expect, test } from "vitest";

import { CompletionContext } from "@codemirror/autocomplete";
import { EditorState } from "@codemirror/state";
import { cssCompletionSource } from "@codemirror/lang-css";
import { ensureSyntaxTree, syntaxTree } from "@codemirror/language";
import { forEachDiagnostic } from "@codemirror/lint";

import { EditorView } from "@codemirror/view";

import { diagnosticsOf, extensionsFor, goToLine, languageOf } from "./code_editor.js";

// WHAT THE ELEMENT CSS BOX ACTUALLY CONTAINS. The author's text is wrapped in `.pb-xxxxxxxx { … }`
// before it is served, so the box is a DECLARATION LIST — the element is already chosen, and writing
// a selector is how the mistake happens. Parsed with the grammar's default `StyleSheet` top rule the
// top level is where selectors go instead, and every reader downstream inherits that reading.
function stateOf(doc) {
  return EditorState.create({ doc, extensions: languageOf("css") });
}

function completionsAt(doc) {
  const state = stateOf(doc);
  const pos = doc.length;

  ensureSyntaxTree(state, pos, 5000);

  const result = cssCompletionSource(new CompletionContext(state, pos, false));

  return result ? result.options.map((option) => option.label) : [];
}

describe("the CSS box parses its contents as declarations", () => {
  test("the top of the document is a declaration list, not a stylesheet", () => {
    const state = stateOf("color: red;");
    const tree = ensureSyntaxTree(state, state.doc.length, 5000);

    expect(tree.topNode.name).toBe("Styles");
  });

  // THE BUG THIS FIXES. `dire` at the top level parsed as a `TagName`, and lang-css answers that
  // position with the list it has for it: HTML tag names. So `direction` — and every other property
  // — could not be completed at the one place this box expects them.
  test("a half-typed property completes to properties", () => {
    const labels = completionsAt("dire");

    expect(labels).toContain("direction");
    expect(labels).not.toContain("div");
  });

  test("and so does one written after another declaration", () => {
    expect(completionsAt("color: red;\nbackgr")).toContain("background-color");
  });

  test("a value still completes after the colon", () => {
    expect(completionsAt("display: fl")).toContain("flex");
  });

  // `&` is how the box says "this element", so nesting has to keep working.
  test("nesting still parses, and completes inside the block", () => {
    expect(completionsAt("&:hover {\n  opac")).toContain("opacity");
  });
});

// THE DARK PANE IS A PLACE TEXT GOES TO DIE. Reported on the editor issue as "the text isn't
// legible in the CSS box — the text is dark": the gutter's line numbers were `#56545e`, which is
// 2.4:1 against the pane and effectively invisible, and the way back out of a narrowed pane was
// 3.6:1. Both are readable now, and nothing here is allowed to sink below AA again.
//
// The check reads the SOURCE rather than importing the theme, because `EditorView.theme()` hands
// back an opaque extension — the colours cannot be read back off it. Matching `color:` on a word
// boundary is what keeps `caretColor`, `borderLeftColor` and every `backgroundColor` out: those are
// not text, and a selection tint is supposed to be close to its background.
describe("nothing in the editor's theme is too dark to read", () => {
  // Resolved from the runner's cwd (`assets/`, where `package.json` lives) rather than from
  // `import.meta.url`, which the jsdom transform does not hand back as a file: URL.
  const whole = readFileSync(resolve(process.cwd(), "js/code_editor.js"), "utf8");
  const light = whole.indexOf("// THE LIGHT PANE");
  const source = whole.slice(0, light);
  const lightSource = whole.slice(light);
  const PANE = "#17161a";
  const WHITE = "#ffffff";

  function channel(v) {
    const c = v / 255;
    return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  }

  function luminance(hex) {
    const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
  }

  function contrast(a, b) {
    const [x, y] = [luminance(a), luminance(b)];
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
  }

  const colours = [...source.matchAll(/\bcolor: "(#[0-9a-fA-F]{6})"/g)].map((m) => m[1]);

  test("the theme declares text colours at all", () => {
    expect(colours.length).toBeGreaterThan(5);
  });

  test.each([...new Set(colours)])("%s reads against the pane", (colour) => {
    expect(contrast(colour, PANE)).toBeGreaterThanOrEqual(4.5);
  });

  // The light pane (`data-theme="light"`) is held to the same line against white.
  const lightColours = [...lightSource.matchAll(/\bcolor: "(#[0-9a-fA-F]{6})"/g)].map((m) => m[1]);

  test("the light theme declares text colours too", () => {
    expect(lightColours.length).toBeGreaterThan(5);
  });

  test.each([...new Set(lightColours)])("%s reads against a white card", (colour) => {
    expect(contrast(colour, WHITE)).toBeGreaterThanOrEqual(4.5);
  });

  test("the gutter is readable, and the active line is brighter still", () => {
    const gutter = source.match(/"\.cm-gutters":[^}]*color: "(#[0-9a-fA-F]{6})"/)[1];
    const active = source.match(/"\.cm-activeLineGutter":[^}]*color: "(#[0-9a-fA-F]{6})"/)[1];

    expect(contrast(gutter, PANE)).toBeGreaterThanOrEqual(4.5);
    expect(contrast(active, PANE)).toBeGreaterThan(contrast(gutter, PANE));
  });
});

// CODEMIRROR BUILDS ITS STYLESHEET AT RUNTIME, and this admin serves a CSP that refuses an unmarked
// one. Refused, the editor is not a textarea — it is a live editor with no layout, and nothing says
// so, because the bundle loaded perfectly and the real textarea is already hidden. The facet is what
// keeps it styled; without it the element goes into `document.head` bare.
describe("the editor's own stylesheet is marked for the page's policy", () => {
  function nonceIn(extensions) {
    const state = EditorState.create({ doc: "", extensions });

    return state.facet(EditorView.cspNonce);
  }

  test("the page's nonce is read off a script the server already marked", () => {
    const script = document.createElement("script");

    script.nonce = "test-nonce-value";
    document.head.appendChild(script);

    try {
      expect(nonceIn(extensionsFor("html", () => {}))).toBe("test-nonce-value");
    } finally {
      script.remove();
    }
  });

  // A page with no nonce serves no policy that needs one, and the empty string is the facet's own
  // "none given" — not a value that could match a directive.
  test("and is the empty string when the page carries none", () => {
    expect(nonceIn(extensionsFor("html", () => {}))).toBe("");
  });
});

// An editor kind's Code view is JSON (a workflow as it is stored), and the findings of a refused
// apply come back from the server as `{line, message}` marks on that text.
describe("a Lua box", () => {
  const text = 'local name = "world"\nreturn "hello " .. name -- greet';

  test("the Lua language resolves, so the script step's code is highlighted", () => {
    expect(languageOf("lua")).toHaveLength(1);

    const state = EditorState.create({ doc: text, extensions: languageOf("lua") });
    const tree = ensureSyntaxTree(state, state.doc.length, 5000);
    const names = new Set();

    tree.iterate({ enter: (node) => names.add(node.name) });

    expect(names).toContain("keyword");
    expect(names).toContain("string");
    expect(names).toContain("comment");
  });
});

// A FIELD'S OWN WORDS. The Automation script step hands its box what a script may call
// (`data-completions` → the hook's `completions` option); they are offered next to whatever the
// language completes on its own, never instead of it.
describe("a box handed completions", () => {
  const completions = [
    { label: "input", type: "variable", detail: "map" },
    { label: "json.encode", type: "function", detail: "(value)" },
  ];

  async function labelsAt(language, doc, options) {
    const state = EditorState.create({
      doc,
      extensions: extensionsFor(language, () => {}, options),
    });
    const pos = doc.length;

    ensureSyntaxTree(state, pos, 5000);

    const context = new CompletionContext(state, pos, true);
    const sources = state.languageDataAt("autocomplete", pos);
    const results = await Promise.all(
      sources.map((source) =>
        typeof source === "function" ? source(context) : { options: source },
      ),
    );

    return results.filter(Boolean).flatMap((result) => result.options.map((o) => o.label));
  }

  test("a Lua box offers the field's words", async () => {
    const labels = await labelsAt("lua", "local x = inp", { completions });

    expect(labels).toContain("input");
    expect(labels).toContain("json.encode");
    expect(await labelsAt("lua", "json.en", { completions })).toContain("json.encode");
  });

  test("a CSS box keeps completing properties next to the field's words", async () => {
    const labels = await labelsAt("css", "dire", { completions });

    expect(labels).toContain("direction");
    expect(labels).toContain("input");
  });

  test("a box handed none, or an empty list, offers only its language's", async () => {
    expect(await labelsAt("lua", "inp", {})).not.toContain("input");
    expect(await labelsAt("lua", "inp", { completions: [] })).not.toContain("input");
    expect(await labelsAt("css", "dire", { completions: [] })).toContain("direction");
  });
});

describe("a JSON box", () => {
  const text = '{\n  "groups": [],\n  "edges": []\n}';

  test("the JSON language resolves and parses the text", () => {
    const state = EditorState.create({ doc: text, extensions: languageOf("json") });
    const tree = ensureSyntaxTree(state, state.doc.length, 5000);

    expect(tree.topNode.name).toBe("JsonText");
    expect(syntaxTree(state).resolve(4, 1).name).toBe("PropertyName");
  });

  test("a mark lands on its whole line, and one past the end on the last line", () => {
    const doc = EditorState.create({ doc: text }).doc;
    const [second, past] = diagnosticsOf(doc, [
      { line: 2, message: "Group \"check\" has no way in." },
      { line: 99, message: "A closing bracket is missing." },
    ]);

    expect(doc.sliceString(second.from, second.to)).toBe('  "groups": [],');
    expect(second.severity).toBe("error");
    expect(past.from).toBe(doc.line(4).from);
  });

  test("marks without a message are not drawn", () => {
    const doc = EditorState.create({ doc: text }).doc;

    expect(diagnosticsOf(doc, [{ line: 1 }, null])).toEqual([]);
    expect(diagnosticsOf(doc, undefined)).toEqual([]);
  });

  test("the view draws the marks it is created with", async () => {
    await import("./code_editor.js");

    const parent = document.createElement("div");
    document.body.appendChild(parent);

    const view = window.PbCodeMirror.create(parent, text, "json", () => {}, {
      marks: [{ line: 3, message: "Pipe from nowhere." }],
    });

    const found = [];
    forEachDiagnostic(view.state, (diagnostic, from) => found.push([diagnostic.message, from]));

    expect(found).toEqual([["Pipe from nowhere.", view.state.doc.line(3).from]]);
    expect(parent.querySelector(".cm-gutter-lint")).not.toBeNull();

    window.PbCodeMirror.setMarks(view, []);
    found.length = 0;
    forEachDiagnostic(view.state, (diagnostic) => found.push(diagnostic.message));
    expect(found).toEqual([]);

    view.destroy();
    parent.remove();
  });

  test("a read-only box refuses typing", () => {
    const state = EditorState.create({
      doc: text,
      extensions: extensionsFor("json", () => {}, { readOnly: true }),
    });

    expect(state.readOnly).toBe(true);
  });
});

describe("Show it", () => {
  test("goToLine chooses the line in the editor inside the host and says it did", async () => {
    await import("./code_editor.js");

    const host = document.createElement("div");
    document.body.appendChild(host);
    const view = window.PbCodeMirror.create(host, "{\n  \"a\": 1\n}", "json", () => {}, {
      theme: "light",
    });

    expect(window.PbCodeMirror.goToLine(host, 2)).toBe(true);
    expect(view.state.selection.main.from).toBe(view.state.doc.line(2).from);
    expect(view.state.selection.main.to).toBe(view.state.doc.line(2).to);

    expect(goToLine(host, 0)).toBe(false);
    view.destroy();
    host.remove();
  });

  test("and answers false when the host holds no editor", () => {
    const host = document.createElement("div");
    host.innerHTML = "<textarea>{}</textarea>";

    expect(goToLine(host, 1)).toBe(false);
    expect(goToLine(null, 1)).toBe(false);
  });
});
