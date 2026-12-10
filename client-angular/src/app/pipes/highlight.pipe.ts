import { PipeTransform, Pipe } from "@angular/core";
import { DomSanitizer, SafeHtml } from "@angular/platform-browser";

const HTML_ESCAPES: { [char: string]: string } = {
  "&": "&amp;",
  "<": "&lt;",
  ">": "&gt;",
  '"': "&quot;",
  "'": "&#39;"
};

function escapeHtml(text: string): string {
  return text.replace(/[&<>"']/g, char => HTML_ESCAPES[char]);
}

// Highlights the search terms in a product name. The output is bound with
// [innerHTML] and marked as trusted, so every piece of the name is HTML-escaped:
// the only markup in the result is the highlight <span> this pipe adds itself.
// Matching runs on the raw text and each piece is escaped afterwards, so a
// search can never match inside an entity such as "&amp;".
@Pipe({
  standalone: false,
  name: "highlight" })
export class HighlightPipe implements PipeTransform {
  constructor(public sanitizer: DomSanitizer) {}
  transform(text: string, search): SafeHtml {
    if (search && text) {
      const terms = String(search)
        .split(" ")
        .filter(t => t.length > 0)
        .map(t => t.replace(/[\-\[\]\/\{\}\(\)\*\+\?\.\\\^\$\|]/g, "\\$&"));
      if (terms.length === 0) return text;
      const regex = new RegExp(terms.join("|"), "gi");
      const raw = String(text);
      let html = "";
      let last = 0;
      for (const match of raw.matchAll(regex)) {
        html += escapeHtml(raw.slice(last, match.index));
        html += `<span style='background-color:yellow'>${escapeHtml(match[0])}</span>`;
        last = match.index + match[0].length;
      }
      html += escapeHtml(raw.slice(last));
      return this.sanitizer.bypassSecurityTrustHtml(html);
    } else return text;
  }
}
