BUNDLE_ID="in.mfayaz.replcat"

defaults delete "$BUNDLE_ID"

rm -rf "$HOME/Library/Containers/$BUNDLE_ID"
rm -rf "$HOME/Library/Application Support/$BUNDLE_ID"
rm -rf "$HOME/Library/Caches/$BUNDLE_ID"
rm -rf "$HOME/Library/Preferences/$BUNDLE_ID.plist"
rm -rf "$HOME/Library/Saved Application State/$BUNDLE_ID.savedState"
