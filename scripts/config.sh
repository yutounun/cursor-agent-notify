# cursor-agent-notify — user-editable messages
# Copy is installed to ~/.config/cursor-agent-notify/config.sh
#
# Use __QUERY__ in MESSAGES_WITH_QUERY where the last user question should appear.

NOTIFICATION_TITLE="Agent"

# Optional: path to Cursor app icon (macOS). Leave empty to skip -appIcon.
CURSOR_APP_ICON="/Applications/Cursor.app/Contents/Resources/Cursor.icns"

# Optional: open this URL when the notification is clicked (empty to disable -open)
OPEN_URL="cursor://anysphere.cursor-deeplink/glass"

# Optional: bring this app to the front with terminal-notifier -activate (empty to disable)
CURSOR_BUNDLE_ID="com.todesktop.230313mzl4w4u92"

# Log file for debugging (empty to disable logging)
LOG_FILE="${LOG_FILE:-/tmp/cursor-agent-notify.log}"

MESSAGES_WITH_QUERY=(
  'Done! "__QUERY__" is ready to review'
  'Finished "__QUERY__" — take a look'
  '"__QUERY__" is all set'
  'Wrapped up "__QUERY__" for you'
  '"__QUERY__" — done and dusted'
)

MESSAGES_WITHOUT_QUERY=(
  'All done! Come take a look'
  'Finished! Ready for your review'
  'Task complete — over to you'
  'Done! Check it out'
  'All wrapped up'
)
