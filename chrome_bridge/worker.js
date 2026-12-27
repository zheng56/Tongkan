const HOST = "org.noca.tongkan";
const CONNECTION = "tongkan-player";

function installBridge() {
  let active;
  const setBadge = async (tabId, text) => {
    await chrome.action.setBadgeText({tabId, text});
  };
  const close = (session, badge = "") => {
    if (session !== active) return;
    active = undefined;
    session.page.disconnect();
    session.native.disconnect();
    setBadge(session.id, badge).catch(error => console.warn(error.message));
  };
  chrome.runtime.onConnect.addListener(page => {
    const id = page.sender?.tab?.id;
    if (page.name !== CONNECTION || id === undefined || page.sender.frameId !== 0) return;
    if (active) close(active);
    const native = chrome.runtime.connectNative(HOST);
    const session = {id, page, native};
    active = session;
    native.onDisconnect.addListener(() => {
      if (chrome.runtime.lastError) console.warn(chrome.runtime.lastError.message);
      close(session, "!");
    });
    page.onDisconnect.addListener(() => close(session));
    page.onMessage.addListener(message => {
      if (active === session) native.postMessage(message);
    });
    native.onMessage.addListener(async status => {
      if (active === session) await setBadge(id, status.hasTime ? "ON" : "URL");
    });
  });
  chrome.action.onClicked.addListener(async tab => {
    if (active?.id === tab.id) return close(active);
    try {
      await chrome.scripting.executeScript({target:{tabId:tab.id},files:["player.js"]});
    } catch (error) {
      console.warn(error.message);
      await setBadge(tab.id,"!");
    }
  });
}
installBridge();
