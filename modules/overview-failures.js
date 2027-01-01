// the failures panel: /failures is what failed over the last week, from the
// journal (scripts/lab-failures.sh), failing first. one still failing is
// red and always shown; one that ran well since is grey, behind a button,
// until it ages out. a unit leads to failure.html, its log and what to do
// about it. asked again a minute after each answer, not while the tab is
// hidden
(function () {
  var box = document.querySelector(".failures");
  if (!box) return;
  var timer = null;
  var asking = false;
  var last = null;
  var showRecovered = false;
  var more = box.querySelector(".more");
  more.addEventListener("click", function () {
    showRecovered = !showRecovered;
    if (last) render(last);
  });

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  }
  function ago(t) {
    var s = Math.max(0, Date.now() / 1000 - t);
    if (s < 3600) return Math.max(1, Math.round(s / 60)) + " min ago";
    if (s < 86400) return Math.round(s / 3600) + " h ago";
    return Math.round(s / 86400) + " d ago";
  }

  function render(f) {
    last = f;
    var list = box.querySelector(".flist");
    list.textContent = "";
    var failing = f.units.filter(function (u) { return u.failing; });
    var recovered = f.units.length - failing.length;
    more.hidden = recovered === 0;
    more.textContent = (showRecovered ? "Hide " : "Show ") + recovered + " recovered";
    f.units.forEach(function (u) {
      if (!u.failing && !showRecovered) return;
      var row = el("div", "fail" + (u.failing ? " failing" : ""));
      var dot = el("span", "dot" + (u.failing ? " down" : ""));
      dot.title = u.failing ? "still failing" : "ran well since";
      row.appendChild(dot);
      var name = el("a", "funit", u.unit);
      name.href = "/failure.html?unit=" + encodeURIComponent(u.unit);
      name.title = "its log, and what to do about it";
      row.appendChild(name);
      var what = el("span", "fwhat",
        (u.count > 1 ? u.count + "× · " : "") + u.result + " · " + ago(u.last) +
        (u.failing ? "" : " · ok since"));
      what.title = "last failed " + new Date(u.last * 1000).toLocaleString();
      row.appendChild(what);
      list.appendChild(row);
    });

    var state = box.querySelector(".state");
    if (failing.length) {
      // the units are listed in the panel below
      state.textContent = failing.length + " failing";
      state.className = "state down";
    } else if (f.units.length) {
      state.textContent = "none failing, " + f.units.length + " recovered in " + f.days + " days";
      state.className = "state up";
    } else {
      state.textContent = "none in " + f.days + " days";
      state.className = "state up";
    }
  }

  function poll() {
    clearTimeout(timer);
    if (asking || document.hidden) return;
    asking = true;
    fetch("/failures", { cache: "no-store" })
      .then(function (r) {
        if (!r.ok) throw new Error(r.status);
        return r.json();
      })
      .then(render)
      .catch(function () {
        var state = box.querySelector(".state");
        state.textContent = "no answer";
        state.className = "state down";
      })
      .then(function () {
        asking = false;
        timer = setTimeout(poll, 60000);
      });
  }
  document.addEventListener("visibilitychange", function () { if (!document.hidden) poll(); });
  poll();
})();
