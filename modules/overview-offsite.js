// the Offsite page: how each disk stands, from /offsite/status (lab-offsite
// status, modules/offsite.nix), and a button for a backup onto a disk that is
// plugged in and set up. asked every 5 seconds while a backup runs, every 30
// otherwise
(function () {
  var box = document.querySelector(".now");
  var rows = document.querySelector(".disks tbody");
  var state = document.querySelector(".state");
  var timer;
  var message = null;

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  function bytes(n) {
    var units = ["B", "kB", "MB", "GB", "TB"];
    var i = 0;
    while (n >= 1000 && i < units.length - 1) { n /= 1000; i++; }
    return (n >= 100 || i === 0 ? n.toFixed(0) : n.toFixed(1)) + " " + units[i];
  }

  function span(s) {
    if (s < 3600) return Math.max(1, Math.round(s / 60)) + " min";
    if (s < 2 * 86400) return Math.floor(s / 3600) + " h " + Math.round((s % 3600) / 60) + " min";
    return Math.round(s / 86400) + " days";
  }

  function when(t) {
    return new Date(t * 1000).toLocaleString(undefined, { dateStyle: "medium", timeStyle: "short" });
  }

  function line(cls, text) {
    var p = el("p", "line" + (cls ? " " + cls : ""), text);
    box.appendChild(p);
    return p;
  }

  function code(text) {
    return el("code", null, text);
  }

  function run(d, button) {
    button.disabled = true;
    button.textContent = "Starting…";
    // X-Lab: lab-status takes a run from this page only
    fetch("/offsite/run/" + d.name, { method: "POST", headers: { "X-Lab": "1" }, cache: "no-store" })
      .then(function (r) {
        return r.text().then(function (t) {
          message = r.ok ? null : t.trim() || "refused";
          poll();
        });
      })
      .catch(function () {
        message = "no answer";
        poll();
      });
  }

  function render(s) {
    box.textContent = "";
    var interval = s.everyDays * s.disks.length * 86400;
    var running = s.disks.filter(function (d) { return d.running; })[0];

    // a refused run, shown once
    if (message) {
      line("bad", message);
      message = null;
    }

    if (running) {
      state.textContent = "backing up";
      state.className = "state loading";
      line(null, "Backing up onto " + running.name + " since " +
        new Date(running.since * 1000).toLocaleTimeString(undefined, { timeStyle: "short" }) +
        ", for " + span(s.now - running.since) + ".");
      if (running.used != null) {
        var first = running.last == null;
        line("muted", bytes(running.used) + " on the disk, of " + bytes(running.size) +
          (first ? "; the first backup ends near the array's " + bytes(s.array) : ""));
        if (first) {
          var track = el("span", "track");
          var fill = el("span", "fill");
          fill.style.width = Math.min(100, (100 * running.used) / s.array).toFixed(1) + "%";
          track.appendChild(fill);
          box.appendChild(track);
        }
      }
      if (running.log.length) box.appendChild(el("pre", "log", running.log.join("\n")));
      line("muted", "This page can be closed, the backup goes on; it unmounts the disk when it is done.");
    } else {
      var plugged = s.disks.filter(function (d) { return d.plugged; });
      plugged.forEach(function (d) {
        var failed = d.result != null && d.result !== "success";
        if (failed) {
          var p = line("bad", d.name + ": the last backup failed, see ");
          p.appendChild(code("journalctl -u borgbackup-job-" + d.name));
        } else if (d.last != null && !d.mounted && s.now - d.last < 6 * 3600) {
          line("good", d.name + " backed up " + span(s.now - d.last) + " ago and unmounted: safe to unplug.");
        }
        var button = el("button", "run", "Back up " + d.name + " now");
        button.addEventListener("click", function () { run(d, button); });
        box.appendChild(button);
      });
      if (!plugged.length) {
        line(null, "No offsite disk plugged in. Next is " + s.next + ": put it into the reader on lab.");
      }
      s.spare.forEach(function (x) {
        var p = line("muted", "In the reader: " + [x.model, bytes(x.size), x.serial].filter(Boolean).join(", ") +
          (x.labels.length ? " (" + x.labels.join(", ") + ")" : "") +
          ", not an offsite disk yet. It is set up from a terminal on lab, and wiped first: ");
        p.appendChild(code("just backup-offsite " + s.next));
      });
      var due = s.disks.filter(function (d) { return d.due; }).length;
      state.textContent = due ? due + " due" : "up to date";
      state.className = "state " + (due ? "down" : "up");
    }

    rows.textContent = "";
    s.disks.forEach(function (d) {
      var tr = el("tr");
      tr.appendChild(el("td", "disk", d.name + (d.plugged ? " · plugged in" : "")));
      tr.appendChild(el("td", null, d.last == null ? "never" : when(d.last) + " (" + span(s.now - d.last) + " ago)"));
      var next;
      if (d.running) next = el("td", null, "backing up");
      else if (d.result != null && d.result !== "success") next = el("td", "bad", "failed");
      else if (d.due) next = el("td", "bad", d.last == null ? "due, never backed up" : "due");
      else next = el("td", null, "by " + new Date((d.last + interval) * 1000).toLocaleDateString(undefined, { dateStyle: "medium" }));
      tr.appendChild(next);
      rows.appendChild(tr);
    });
    return running;
  }

  function poll() {
    clearTimeout(timer);
    fetch("/offsite/status", { cache: "no-store" })
      .then(function (r) {
        if (!r.ok) throw new Error(r.status);
        return r.json();
      })
      .then(function (s) {
        timer = setTimeout(poll, render(s) ? 5000 : 30000);
      })
      .catch(function () {
        state.textContent = "no answer";
        state.className = "state down";
        timer = setTimeout(poll, 30000);
      });
  }

  poll();
})();
