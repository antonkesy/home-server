// a failed unit's page, from the failures panel: whether it still fails, the
// commands for it, and the log of its last failed runs (/failures/log, from
// scripts/lab-failures.sh). asked on load only, so a log being read stays put
(function () {
  var unit = new URLSearchParams(location.search).get("unit") || "";
  var state = document.querySelector(".state");
  var runs = document.querySelector(".runs");

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }
  function json(path) {
    return fetch(path, { cache: "no-store" }).then(function (r) {
      if (!r.ok) throw new Error(r.status);
      return r.json();
    });
  }
  // a name may hold systemd's \x2d escapes, which a shell would eat
  function quoted(s) {
    return /^[\w@.:-]+$/.test(s) ? s : "'" + s.replace(/'/g, "'\\''") + "'";
  }

  document.querySelector(".unit").textContent = unit;
  document.title = unit + " · " + document.title;

  Promise.all([json("/failures"), json("/failures/log?unit=" + encodeURIComponent(unit))])
    .then(function (a) {
      var u = a[0].units.filter(function (x) { return x.unit === unit; })[0];
      var d = a[1];
      if (!u || !d.runs.length) {
        state.textContent = "no failure in " + d.days + " days";
        state.className = "state up";
        return;
      }
      state.textContent = (u.failing ? "still failing" : "ran well since") +
        ", failed " + u.count + "× in " + d.days + " days";
      state.className = "state " + (u.failing ? "down" : "up");
      document.querySelector(".about").textContent = d.about === d.runs[0].instance ? "" : d.about;

      var name = quoted(d.runs[0].instance);
      [
        ["How it is now", "systemctl status " + name],
        ["Try it again", "sudo systemctl restart " + name],
        ["All of the last run's log", d.runs[0].invocation
          ? "journalctl INVOCATION_ID=" + d.runs[0].invocation + " + _SYSTEMD_INVOCATION_ID=" + d.runs[0].invocation
          : "journalctl -eu " + name],
      ].forEach(function (c) {
        var dl = document.querySelector(".commands");
        dl.appendChild(el("dt", null, c[0]));
        dl.appendChild(el("dd")).appendChild(el("code", null, c[1]));
      });
      document.querySelector(".do").hidden = false;

      d.runs.forEach(function (r, i) {
        var box = el("details", "run");
        box.open = i === 0;
        box.appendChild(el("summary", null,
          new Date(r.at * 1000).toLocaleString() + " · " + r.result +
          (r.instance === unit + ".service" || r.instance === unit ? "" : " · " + r.instance)));
        if (r.errors) {
          box.appendChild(el("h3", null, "Error lines"));
          box.appendChild(el("pre", "log", r.errors));
          box.appendChild(el("h3", null, "The end of its log"));
        }
        var log = box.appendChild(el("pre", "log", r.log || "nothing left of it in the journal"));
        runs.appendChild(box);
        // a log's end is where it failed
        box.addEventListener("toggle", function () { log.scrollTop = log.scrollHeight; });
        log.scrollTop = log.scrollHeight;
      });
    })
    .catch(function () {
      state.textContent = "no answer";
      state.className = "state down";
    });
})();
