// the uptime panel: uptime kuma's status page for lab (modules/uptime-kuma.nix),
// through /uptime/page (the monitors, by group) and /uptime/beats (each one's
// last 100 checks and its uptime over 24 h). on a wide screen it is a column
// of its own, always open; narrower, a line above the cards that opens. the
// beats are asked again a minute after each answer, not while the tab is
// hidden; uptime kuma itself caches them for a minute
(function () {
  var box = document.querySelector(".kuma");
  if (!box) return;
  var wide = window.matchMedia("(min-width: 1500px)");
  var KEY = "lab-uptime-open";
  var groups = null;
  var timer = null;
  var asking = false;
  // what a beat's status means, as uptime kuma numbers them
  var STATES = { 0: "down", 1: "up", 2: "pending", 3: "maintenance" };

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  }
  function pct(f) {
    var p = 100 * f;
    if (p >= 99.995) return "100 %";
    return p.toFixed(p >= 99 ? 2 : 1) + " %";
  }
  function when(t) {
    // uptime kuma's times are utc, without the zone
    var d = new Date(t.replace(" ", "T") + "Z");
    return isNaN(d) ? t : d.toLocaleString();
  }

  // open for good on a wide screen; narrower, as it was left last time
  function place() {
    box.classList.toggle("pinned", wide.matches);
    box.open = wide.matches || localStorage.getItem(KEY) === "1";
  }
  box.querySelector("summary").addEventListener("click", function (ev) {
    // a monitor's name in the line leads to it, and opens nothing
    if (ev.target.closest("a")) return;
    if (wide.matches) {
      ev.preventDefault();
      return;
    }
    localStorage.setItem(KEY, box.open ? "0" : "1");
  });
  wide.addEventListener("change", place);
  place();

  function link(m, name, cls) {
    var a = el("a", cls, name);
    a.href = box.dataset.kuma + "/dashboard/" + m.id;
    a.title = m.name;
    return a;
  }
  // "2 down: a, b", each name a link to its monitor
  function named(state, word, mons) {
    state.textContent = mons.length + " " + word + ": ";
    mons.forEach(function (x, i) {
      if (i) state.appendChild(document.createTextNode(", "));
      state.appendChild(link(x.m, x.name));
    });
    state.className = "state " + word;
  }

  function render(beats) {
    var list = box.querySelector(".ugroups");
    list.textContent = "";
    var down = [], pending = [], total = 0;
    groups.forEach(function (g) {
      if (!g.monitorList.length) return;
      list.appendChild(el("h3", "", g.name));
      g.monitorList.forEach(function (m) {
        var hist = beats.heartbeatList[m.id] || [];
        var lastBeat = hist[hist.length - 1];
        var state = lastBeat ? STATES[lastBeat.status] || "pending" : "pending";
        // the group's name again in front of the monitor's is left out
        var name = m.name.indexOf(g.name + ": ") === 0 ? m.name.slice(g.name.length + 2) : m.name;
        total++;
        if (state === "down") down.push({ m: m, name: name });
        if (state === "pending") pending.push({ m: m, name: name });

        var row = el("div", "mon " + state);
        var dot = el("span", "dot " + state);
        dot.title = state;
        row.appendChild(dot);
        row.appendChild(link(m, name, "mname"));
        // newest on the right; as many as there is room for
        var bars = el("span", "beats");
        hist.forEach(function (b) {
          var s = el("span", STATES[b.status] || "pending");
          s.title = when(b.time) + " · " + (STATES[b.status] || "?") +
            (b.ping !== null && b.ping !== undefined ? " · " + b.ping + " ms" : "");
          bars.appendChild(s);
        });
        row.appendChild(bars);
        var up = beats.uptimeList[m.id + "_24"];
        var u = el("span", "upct", up === undefined ? "–" : pct(up));
        u.title = "up over the last 24 hours";
        row.appendChild(u);
        list.appendChild(row);
      });
    });

    var state = box.querySelector(".state");
    if (down.length) {
      named(state, "down", down);
    } else if (pending.length) {
      named(state, "pending", pending);
    } else {
      state.textContent = "all " + total + " up";
      state.className = "state up";
    }
  }

  function json(path) {
    return fetch(path, { cache: "no-store" }).then(function (r) {
      if (!r.ok) throw new Error(r.status);
      return r.json();
    });
  }

  function poll() {
    clearTimeout(timer);
    if (asking || document.hidden) return;
    asking = true;
    (groups ? Promise.resolve() : json("/uptime/page").then(function (p) { groups = p.publicGroupList; }))
      .then(function () { return json("/uptime/beats"); })
      .then(render)
      .catch(function () {
        var state = box.querySelector(".state");
        state.textContent = "no answer from uptime kuma";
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
