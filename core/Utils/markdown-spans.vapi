// SPDX-License-Identifier: GPL-3.0-or-later

[CCode (cheader_filename = "markdown_spans.h")]
namespace MarkdownSpans {
    [CCode (cname = "PlanifyMarkdownSpan", has_type_id = false)]
    public struct Span {
        public int start;
        public int end;
        public int priority;
    }

    [CCode (cname = "planify_markdown_select_spans")]
    public static int select (Span[] spans, [CCode (array_length = false)] int[] selected);
}
