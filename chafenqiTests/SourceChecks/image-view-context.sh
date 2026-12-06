#!/bin/sh
set -eu

cd "$(dirname "$0")/../.."

status=0
if git grep -nF '\.managedObjectContext' -- '*.swift' ':!chafenqi/View/v1/**' ':!*_BACKUP_*.swift'; then
    status=1
fi

if git grep -nE 'NSManagedObjectContext|context:[[:space:]]*_context|CoverCache\.fetchRequest|^import CoreData|AsyncImage\(.*context:' -- \
    chafenqi/View/v2 chafenqi/Helper/AsyncImage/AsyncImage.swift \
    chafenqi/Helper/AsyncImage/ImageLoader.swift chafenqi/Helper/ScreenshotMaker.swift; then
    status=1
fi

exit "$status"
