import { HighlightPipe } from "./highlight.pipe";

// The sanitizer stub returns the string it was asked to trust, so the tests
// can inspect the exact HTML the pipe produces.
const sanitizer: any = { bypassSecurityTrustHtml: (html: string) => html };

describe("HighlightPipe", () => {
  const pipe = new HighlightPipe(sanitizer);

  it("highlights matching terms", () => {
    expect(pipe.transform("Green tea", "tea")).toBe("Green <span style='background-color:yellow'>tea</span>");
  });

  it("escapes markup in the product name", () => {
    const html = pipe.transform("<img src=x onerror=alert(1)>", "img") as string;
    expect(html).not.toContain("<img");
    expect(html).toContain("&lt;");
  });

  it("escapes markup in the search text", () => {
    const html = pipe.transform("a<b>c", "<b>") as string;
    expect(html).toBe("a<span style='background-color:yellow'>&lt;b&gt;</span>c");
  });

  it("never matches inside an escaped character", () => {
    expect(pipe.transform("Tom & Jerry", "amp")).toBe("Tom &amp; Jerry");
    expect(pipe.transform("Tom's tea", "39")).toBe("Tom&#39;s tea");
  });

  it("escapes a highlighted ampersand", () => {
    expect(pipe.transform("Tom & Jerry", "&")).toBe("Tom <span style='background-color:yellow'>&amp;</span> Jerry");
  });

  it("returns the text unchanged without a search", () => {
    expect(pipe.transform("<b>x</b>", "")).toBe("<b>x</b>");
  });
});
