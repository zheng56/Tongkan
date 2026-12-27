(() => {
  const SAMPLE_MS = 500;
  const channel = chrome.runtime.connect({name:"tongkan-player"});
  function videoLink() {
    const link = new URL(location.href);
    if (!["https:", "http:"].includes(link.protocol)) return "";
    if (link.username || link.password) return "";
    const bilibili = /(^|\.)bilibili\.com$/.test(link.hostname);
    const youtube = /(^|\.)youtube\.com$/.test(link.hostname);
    const allowed = bilibili ? ["p","bvid","aid","cid"] : youtube ? ["v","list","index"] : ["v","id","p"];
    for (const name of [...link.searchParams.keys()]) {
      if (!allowed.includes(name)) link.searchParams.delete(name);
    }
    link.hash = "";
    return link.href;
  }
  const firstLink = videoLink();
  function publish() {
    if (!firstLink || firstLink !== videoLink()) return stop();
    if (document.hidden) return;
    const candidates = [...document.querySelectorAll("video")].map(video => {
      const rect = video.getBoundingClientRect();
      const area = Math.max(0,Math.min(innerWidth,rect.right)-Math.max(0,rect.left)) *
        Math.max(0,Math.min(innerHeight,rect.bottom)-Math.max(0,rect.top));
      return {video,area};
    }).filter(item => item.area>0).sort((a,b) => b.area-a.area);
    const video = document.querySelector(".ad-showing") ? null : candidates[0]?.video;
    const author = document.querySelector('meta[name="author"]')?.content ||
      document.querySelector('ytd-watch-metadata #owner #channel-name a, .up-name')?.textContent || "";
    const duration = video && Number.isFinite(video.duration) ? Math.floor(video.duration) : null;
    const time = duration && video.readyState > 0 && !video.seeking ? video.currentTime : null;
    const source = {title: document.title.slice(0,500),link:firstLink,author:author.trim().slice(0,150),duration};
    channel.postMessage({source,time,recordedAt:Date.now()/1000});
  }
  const timer = setInterval(publish,SAMPLE_MS);
  function release() {
    clearInterval(timer);
    window.removeEventListener("pagehide",stop);
  }
  function stop() {
    release();
    channel.disconnect();
  }
  channel.onDisconnect.addListener(release);
  window.addEventListener("pagehide",stop,{once:true});
  publish();
})();
