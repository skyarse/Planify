// SPDX-License-Identifier: GPL-3.0-or-later

use std::collections::BTreeMap;
use std::ffi::c_int;
use std::slice;

#[repr(C)]
pub struct Span {
    start: c_int,
    end: c_int,
    priority: c_int,
}

#[no_mangle]
/// # Safety
/// For a positive count, both buffers must contain that many elements, be
/// aligned, and be disjoint. The input must contain nonempty spans.
pub unsafe extern "C" fn planify_markdown_select_spans(
    spans: *const Span,
    count: c_int,
    selected: *mut c_int,
) -> c_int {
    if count <= 0 || spans.is_null() || selected.is_null() {
        return 0;
    }

    let spans = unsafe { slice::from_raw_parts(spans, count as usize) };
    let mut indexes: Vec<_> = (0..spans.len())
        .filter(|&index| {
            let span = &spans[index];
            span.start >= 0 && span.end > span.start
        })
        .collect();
    indexes.sort_unstable_by_key(|&index| {
        let span = &spans[index];
        (span.priority, span.start, index)
    });

    // Accepted spans are disjoint. If the last one starting before the
    // candidate's end does not overlap, none of the earlier ones can.
    let mut accepted = BTreeMap::<c_int, usize>::new();
    for index in indexes {
        let span = &spans[index];
        let overlaps = accepted
            .range(..span.end)
            .next_back()
            .is_some_and(|(_, &previous)| spans[previous].end > span.start);
        if !overlaps {
            accepted.insert(span.start, index);
        }
    }

    let length = accepted.len();
    for (offset, index) in accepted.into_values().enumerate() {
        unsafe { selected.add(offset).write(index as c_int) };
    }
    length as c_int
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ptr;

    #[test]
    fn skips_empty_negative_and_null_inputs() {
        let mut selected = [-1; 4];
        assert_eq!(unsafe { planify_markdown_select_spans(ptr::null(), 1, selected.as_mut_ptr()) }, 0);

        let spans = [
            Span { start: 0, end: 0, priority: 1 },
            Span { start: -2, end: 3, priority: 1 },
            Span { start: 0, end: 5, priority: 2 },
            Span { start: 2, end: 6, priority: 1 },
        ];
        let count = unsafe {
            planify_markdown_select_spans(spans.as_ptr(), spans.len() as c_int, selected.as_mut_ptr())
        };
        assert_eq!(count, 1);
        assert_eq!(selected[0], 3);
    }

    #[test]
    fn returns_disjoint_spans_sorted_by_start() {
        let spans = [
            Span { start: 10, end: 15, priority: 2 },
            Span { start: 0, end: 4, priority: 1 },
            Span { start: 4, end: 10, priority: 3 },
        ];
        let mut selected = [-1; 3];
        let count = unsafe {
            planify_markdown_select_spans(spans.as_ptr(), spans.len() as c_int, selected.as_mut_ptr())
        };
        assert_eq!(count, 3);
        assert_eq!(selected, [1, 2, 0]);
    }

    #[test]
    fn prefers_lower_priority_on_nested_overlap() {
        let spans = [
            Span { start: 0, end: 20, priority: 2 },
            Span { start: 3, end: 8, priority: 1 },
            Span { start: 12, end: 18, priority: 1 },
        ];
        let mut selected = [-1; 3];
        let count = unsafe {
            planify_markdown_select_spans(spans.as_ptr(), spans.len() as c_int, selected.as_mut_ptr())
        };
        assert_eq!(count, 2);
        assert_eq!(&selected[..2], &[1, 2]);
    }

    #[test]
    fn handles_zero_count_and_null_output() {
        let spans = [Span { start: 0, end: 3, priority: 1 }];
        let mut selected = [-1; 1];
        assert_eq!(unsafe { planify_markdown_select_spans(spans.as_ptr(), 0, selected.as_mut_ptr()) }, 0);
        assert_eq!(unsafe { planify_markdown_select_spans(spans.as_ptr(), 1, ptr::null_mut()) }, 0);
    }
}
