// Switch to a tab as soon as it's opened from another tab. A link opened
// with a middle-click (or Ctrl+click) opens in the background; this brings it
// to the front. Tabs opened without an opener, like a new empty tab or ones
// that extensions open in the background, are left alone. No permissions are
// needed: openerTabId and active come with every tab.
chrome.tabs.onCreated.addListener((tab) => {
  if (tab.openerTabId !== undefined && !tab.active) {
    chrome.tabs.update(tab.id, { active: true });
  }
});
