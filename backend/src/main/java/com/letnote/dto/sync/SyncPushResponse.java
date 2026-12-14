package com.letnote.dto.sync;

public record SyncPushResponse(
    int received,
    int accepted,
    int duplicates,
    Long latestCursor
) {
}