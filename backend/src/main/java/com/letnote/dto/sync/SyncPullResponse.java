package com.letnote.dto.sync;

import java.util.List;

public record SyncPullResponse(
    List<SyncChangeResponse> changes,
    Long nextCursor,
    boolean hasMore
) {
}