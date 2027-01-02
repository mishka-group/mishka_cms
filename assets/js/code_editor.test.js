// SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
//
// SPDX-License-Identifier: Apache-2.0

import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import { describe, expect, test, vi } from "vitest";

import {
  acceptCompletion,
  CompletionContext,
  currentCompletions,
  startCompletion,
} from "@codemirror/autocomplete";
import { EditorState } from "@codemirror/state";
import { cssCompletionSource } from "@codemirror/lang-css";
import { ensureSyntaxTree, syntaxTree } from "@codemirror/language";
import { forEachDiagnostic, forceLinting, openLintPanel } from "@codemirror/lint";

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

// The editor does its completing and linting on its own clocks; fake timers run them to the end.
async function settled() {
  await vi.advanceTimersByTimeAsync(2000);
}

// A box mounted as the hook mounts it, with the cursor where `|` stands in `written`.
async function box(written, language, options = {}) {
  vi.useFakeTimers();
  await import("./code_editor.js");

  const parent = document.createElement("div");
  document.body.appendChild(parent);

  const at = written.indexOf("|");
  const doc = at < 0 ? written : written.slice(0, at) + written.slice(at + 1);
  const view = window.PbCodeMirror.create(parent, doc, language, () => {}, options);
  if (at >= 0) view.dispatch({ selection: { anchor: at } });
  view.focus();

  return {
    view,
    parent,
    text: () => {
      const text = view.state.doc.toString();
      const head = view.state.selection.main.head;

      return `${text.slice(0, head)}|${text.slice(head)}`;
    },
    offered: async () => {
      startCompletion(view);
      await settled();
      return currentCompletions(view.state).map((option) => option.label);
    },
    marks: async () => {
      forceLinting(view);
      await settled();

      const found = [];
      forEachDiagnostic(view.state, (diagnostic, from) =>
        found.push([view.state.doc.lineAt(from).number, diagnostic.message]),
      );
      return found;
    },
    close: () => {
      view.destroy();
      parent.remove();
      vi.useRealTimers();
    },
  };
}

const values = [
  { label: "input.name", type: "variable", detail: "text" },
  { label: "steps.find.output", type: "variable", detail: "any value" },
];

describe("a template box", () => {
  test.each([
    ["Hello |"],
    ["Hello {|"],
    ["Hello input|"],
    ["Hello {{input.name}} inp|"],
    ["Hello {{ no way|"],
  ])("offers no value at %s", async (written) => {
    const editor = await box(written, "template", { completions: values });

    expect(await editor.offered()).toEqual([]);
    editor.close();
  });

  test.each([["Hello {{|"], ["Hello {{ |"], ["a {{{inp|"], ["Dear {{na|}}, hello"]])(
    "offers the values at %s",
    async (written) => {
      const editor = await box(written, "template", { completions: values });

      expect(await editor.offered()).toContain("input.name");
      editor.close();
    },
  );

  test.each([
    ["Hi {{na|", "Hi {{input.name}}|"],
    ["Hi {{ na|", "Hi {{ input.name }}|"],
    ["Hi {{na|}} there", "Hi {{input.name}}| there"],
    ["Hi {{ na| }} there", "Hi {{ input.name }}| there"],
    ["Hi {{na|} there", "Hi {{input.name}}| there"],
    ["Hi {{in|put.nam}} there", "Hi {{input.name}}| there"],
    ["Hi {{|world", "Hi {{input.name}}|world"],
  ])("a value picked at %s closes its braces once", async (written, expected) => {
    const editor = await box(written, "template", { completions: values.slice(0, 1) });

    await editor.offered();
    expect(acceptCompletion(editor.view)).toBe(true);
    expect(editor.text()).toBe(expected);
    editor.close();
  });

  test("typing the braces opens the list by itself", async () => {
    const editor = await box("Hi |", "template", { completions: values });

    for (const key of ["{", "{"]) {
      editor.view.dispatch(editor.view.state.replaceSelection(key), { userEvent: "input.type" });
    }
    await settled();

    expect(currentCompletions(editor.view.state).map((option) => option.label)).toContain(
      "input.name",
    );
    editor.close();
  });

  test("a whole placeholder stands out and the words around it do not", async () => {
    const editor = await box("Order {{ input.id }} (it's {ready}) {{ no way }}", "template");
    const marked = [...editor.parent.querySelectorAll(".cm-line span")];

    expect(marked.map((span) => span.textContent)).toEqual(["{{ input.id }}"]);
    editor.close();
  });

  test("has no line numbers, closes no bracket or quote, and checks spelling", async () => {
    const editor = await box("|", "template");
    const typed = (key) =>
      editor.view.state
        .facet(EditorView.inputHandler)
        .some((handle) => handle(editor.view, 0, 0, key, () => editor.view.state.update({})));

    expect(editor.parent.querySelector(".cm-lineNumbers")).toBeNull();
    expect(typed("(")).toBe(false);
    expect(typed('"')).toBe(false);
    expect(editor.view.contentDOM.getAttribute("spellcheck")).toBe("true");
    editor.close();
  });

  test("a code box keeps its line numbers and no spell check", async () => {
    const editor = await box("|", "lua");

    expect(editor.parent.querySelector(".cm-lineNumbers")).not.toBeNull();
    expect(editor.view.contentDOM.getAttribute("spellcheck")).toBe("false");
    editor.close();
  });

  test("a value's colour reads against its tint, dark and light", () => {
    const source = readFileSync(resolve(process.cwd(), "js/code_editor.js"), "utf8");
    const tinted = [
      ...source.matchAll(/tag: valueTag, color: "(#\w{6})", backgroundColor: "(#\w{6})"/g),
    ];
    const luminance = (hex) => {
      const [r, g, b] = [1, 3, 5]
        .map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
        .map((c) => (c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)));

      return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    };

    expect(tinted).toHaveLength(2);

    for (const [, colour, tint] of tinted) {
      const [x, y] = [luminance(colour), luminance(tint)];
      expect((Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)).toBeGreaterThanOrEqual(4.5);
    }
  });
});

describe("a broken JSON text", () => {
  test.each([
    ['{\n  "a": 1,\n}', 3],
    ['{\n  "a": 1\n  "b": 2\n}', 3],
    ['{\n  "a": tru\n}', 2],
    ['{\n  "a": 1\n', 2],
    ["[1, 2]]", 1],
  ])("%j has one mark, on line %i", async (written, line) => {
    const editor = await box(written, "json");

    expect(await editor.marks()).toEqual([[line, expect.stringMatching(/^This is not valid JSON\./)]]);
    expect(editor.parent.querySelector(".cm-gutter-lint")).not.toBeNull();
    editor.close();
  });

  test.each([[""], ["  \n\n"], ['{"a": 1}'], ["12"]])("%j has none", async (written) => {
    const editor = await box(written, "json");

    expect(await editor.marks()).toEqual([]);
    editor.close();
  });

  test("the mark goes once the text is whole again", async () => {
    const editor = await box("{", "json");

    expect(await editor.marks()).toHaveLength(1);
    editor.view.dispatch({ changes: { from: 1, insert: "}" } });
    expect(await editor.marks()).toEqual([]);
    editor.close();
  });

  test("the server's marks stay beside it while the text is typed", async () => {
    const editor = await box('{\n  "a": 1\n}', "json", {
      marks: [{ line: 2, message: "Group has no way in." }],
    });

    editor.view.dispatch({ changes: { from: 0, insert: "\n" } });
    expect(await editor.marks()).toEqual([[3, "Group has no way in."]]);

    window.PbCodeMirror.setMarks(editor.view, []);
    expect(await editor.marks()).toEqual([]);
    editor.close();
  });

  test("a box of another language has no JSON marks", async () => {
    const editor = await box("{", "lua");

    expect(await editor.marks()).toEqual([]);
    expect(editor.parent.querySelector(".cm-gutter-lint")).toBeNull();
    editor.close();
  });
});

describe("completions with a section", () => {
  const completions = [
    {
      label: "ok",
      detail: "number",
      info: "Ways that worked.",
      section: { name: "Words you can use", rank: 1000 },
    },
    {
      label: "input.name",
      detail: "text",
      info: "What Find gives.",
      section: { name: "Find the order", rank: 1 },
    },
  ];

  test("stand under their headings, lowest rank first, with their detail and info", async () => {
    const editor = await box("|", "json", { completions });

    await editor.offered();

    const list = document.querySelector(".cm-tooltip-autocomplete");
    const rows = [...list.querySelectorAll("ul > *")].map((row) => row.textContent);

    expect(rows).toEqual(["Find the order", "input.nametext", "Words you can use", "oknumber"]);
    expect(document.querySelector(".cm-completionInfo").textContent).toBe("What Find gives.");
    editor.close();
  });
});

describe("the server's marks", () => {
  const doc = EditorState.create({ doc: "one two\nrond < 3" }).doc;
  const marked = (mark) => {
    const [found] = diagnosticsOf(doc, [{ message: "Did you mean `round`?", ...mark }]);

    return [doc.sliceString(found.from, found.to), found.severity];
  };

  test.each([
    [{ line: 2, column: 1, end_column: 5 }, ["rond", "error"]],
    [{ line: 2, column: 1, end_column: 5, severity: "warning" }, ["rond", "warning"]],
    [{ line: 2, severity: "loud" }, ["rond < 3", "error"]],
    [{ line: 2, column: 6, end_column: 99 }, ["< 3", "error"]],
    [{ line: 2, column: 40, end_column: 50 }, ["rond < 3", "error"]],
    [{ line: 2, column: 5, end_column: 5 }, ["rond < 3", "error"]],
    [{ line: 2, column: 3 }, ["rond < 3", "error"]],
    [{ line: 2, column: "x", end_column: 1.5 }, ["rond < 3", "error"]],
    [{ line: 9, column: 1, end_column: 4 }, ["ron", "error"]],
  ])("%j marks its range", (mark, expected) => {
    expect(marked(mark)).toEqual(expected);
  });

  test("a message with markup in it is drawn as text", async () => {
    const editor = await box("rond < 3", "lua", {
      marks: [{ line: 1, column: 1, end_column: 5, severity: "warning", message: "<b>no</b>" }],
    });

    openLintPanel(editor.view);
    const panel = editor.parent.querySelector(".cm-panel-lint");

    expect(panel.textContent).toContain("<b>no</b>");
    expect(panel.querySelector("b")).toBeNull();
    expect(editor.parent.querySelector(".cm-lintRange-warning").textContent).toBe("rond");
    editor.close();
  });
});

describe("Escape", () => {
  const completions = [{ label: "input.name" }];

  async function escaped(editor) {
    const reached = vi.fn();
    window.addEventListener("keydown", reached);
    editor.view.contentDOM.dispatchEvent(
      new KeyboardEvent("keydown", { key: "Escape", keyCode: 27, bubbles: true }),
    );
    window.removeEventListener("keydown", reached);

    return reached.mock.calls.length;
  }

  test.each(["template", "lua"])(
    "that closes the list of a %s box goes no further, the next one does",
    async (language) => {
      const editor = await box(language === "template" ? "{{|" : "inp|", language, {
        completions,
      });

      expect(await editor.offered()).toContain("input.name");
      expect(await escaped(editor)).toBe(0);
      expect(currentCompletions(editor.view.state)).toEqual([]);
      expect(await escaped(editor)).toBe(1);
      editor.close();
    },
  );
});

describe("the box's name for a screen reader", () => {
  async function contentIn(attributes) {
    await import("./code_editor.js");

    const element = document.createElement("div");
    for (const [name, value] of Object.entries(attributes)) element.setAttribute(name, value);
    const parent = element.appendChild(document.createElement("div"));
    const view = window.PbCodeMirror.create(parent, "", "lua", () => {});
    const content = view.contentDOM;
    view.destroy();

    return content;
  }

  test("is the label and the note the hook's element carries", async () => {
    const content = await contentIn({ "data-label": "Code", "data-described-by": "code-note" });

    expect(content.getAttribute("aria-label")).toBe("Code");
    expect(content.getAttribute("aria-describedby")).toBe("code-note");
  });

  test("and is left out when it carries none", async () => {
    const content = await contentIn({});

    expect(content.hasAttribute("aria-label")).toBe(false);
    expect(content.hasAttribute("aria-describedby")).toBe(false);
  });
});

// jsdom has no popovers, so the box is told it stands in an open one.
describe("Escape in a box shown as a popover", () => {
  async function pressed(editor) {
    const reached = vi.fn();
    const press = new KeyboardEvent("keydown", {
      key: "Escape",
      keyCode: 27,
      bubbles: true,
      cancelable: true,
    });

    window.addEventListener("keydown", reached);
    editor.view.contentDOM.dispatchEvent(press);
    window.removeEventListener("keydown", reached);

    return { reached: reached.mock.calls.length, prevented: press.defaultPrevented };
  }

  async function popoverBox(written, options) {
    Object.defineProperty(HTMLElement.prototype, "popover", { configurable: true, value: null });
    const editor = await box(written, "lua", options);
    vi.spyOn(editor.view.dom, "closest").mockImplementation((selector) =>
      selector === ":popover-open" ? editor.parent : null,
    );

    return {
      ...editor,
      close: () => {
        delete HTMLElement.prototype.popover;
        editor.close();
      },
    };
  }

  test("goes no further and is left for the browser to close it with", async () => {
    const editor = await popoverBox("x|");

    expect(await pressed(editor)).toEqual({ reached: 0, prevented: false });
    editor.close();
  });

  test("closes an open list first", async () => {
    const editor = await popoverBox("inp|", { completions: [{ label: "input" }] });

    await editor.offered();
    expect(await pressed(editor)).toEqual({ reached: 0, prevented: true });
    expect(currentCompletions(editor.view.state)).toEqual([]);
    expect(await pressed(editor)).toEqual({ reached: 0, prevented: false });
    editor.close();
  });

  test("outside a popover passes on", async () => {
    const editor = await box("x|", "lua");

    expect(await pressed(editor)).toEqual({ reached: 1, prevented: false });
    editor.close();
  });

  test("asks no browser without popovers about them", async () => {
    const editor = await box("x|", "lua");
    const closest = vi.spyOn(editor.view.dom, "closest");

    expect(await pressed(editor)).toEqual({ reached: 1, prevented: false });
    expect(closest).not.toHaveBeenCalledWith(":popover-open");
    editor.close();
  });
});
