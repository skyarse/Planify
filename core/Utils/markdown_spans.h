/* SPDX-License-Identifier: GPL-3.0-or-later */
#ifndef PLANIFY_MARKDOWN_SPANS_H
#define PLANIFY_MARKDOWN_SPANS_H

#include <glib.h>

typedef struct {
    gint start;
    gint end;
    gint priority;
} PlanifyMarkdownSpan;

G_GNUC_INTERNAL gint planify_markdown_select_spans(
    const PlanifyMarkdownSpan *spans, gint count, gint *selected
);

#endif
