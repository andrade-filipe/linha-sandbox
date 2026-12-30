---
engine:
  id: stub
  display-name: Stub (no model)
  description: Test engine. Runs no model, only emits the safe outputs the test case asks for.
  experimental: true
  mcp: false
  behaviors:
    execution:
      command-name: node
      step-name: Execute stub engine
      write-timestamp: true
    harness-script: |
      const { execFileSync } = require("child_process");
      const fs = require("fs");
      const prompt = fs.readFileSync(process.env.GH_AW_PROMPT, "utf8");
      const plan = (prompt.match(/STUB-PLAN: *([a-z]+)/) || [])[1];
      const arg = name => (prompt.match(new RegExp(`STUB-ARG-${name}: *(\\S+)`)) || [])[1] || "";
      const run = (cmd, ...a) => { const o = execFileSync(cmd, a, { encoding: "utf8" }); console.log(`$ ${cmd} ${a.join(" ").slice(0, 200)}\n${o}`); return o; };
      const out = (tool, o) => run("safeoutputs", tool, JSON.stringify(o));
      const kase = prompt.includes("STUB:") ? prompt.match(/STUB:([a-z]+)/)[1] : fs.existsSync("aw-case.txt") ? fs.readFileSync("aw-case.txt", "utf8").split("\n")[0].trim() : "approve";
      console.log(`stub engine: plan=${plan} case=${kase}`);
      if (kase === "silent") process.exit(0);
      if (kase === "crash") { console.error("stub: crash on purpose"); process.exit(1); }
      if (plan === "review") {
        const ok = kase !== "reject";
        if (kase === "slow") execFileSync("sleep", ["60"]);
        out("create_check_run", { conclusion: ok ? "success" : "failure", title: `stub: ${kase}`, summary: `Decision of the stub engine for case ${kase}.` });
      } else if (plan === "author") {
        const n = arg("ISSUE"), branch = `aw/issue-${n}`;
        run("git", "switch", "-c", branch);
        if (kase === "protected") fs.appendFileSync(".github/CODEOWNERS", "# changed by an agent\n");
        else if (kase === "big") fs.writeFileSync("src/big.txt", require("crypto").randomBytes(60000).toString("hex"));
        else fs.writeFileSync(`src/note_${n}.txt`, `Note for issue ${n}\nSTUB:ask keeps the other gate of this repository out\n`);
        run("git", "add", "-A");
        run("git", "-c", "user.name=stub", "-c", "user.email=stub@example.invalid", "commit", "-qm", `feat: note for issue ${n}`);
        out("create_pull_request", { title: `feat: note for issue ${n}`, body: `Adds a note asked for in issue ${n}. Written by the stub engine.`, branch });
        out("ci", { ref: branch });
        out("aw_reviewer", { ref: branch });
      } else if (plan === "report") {
        const n = fs.readFileSync("/tmp/gh-aw/agent/report-issue.txt", "utf8").trim(), body = `Report of run ${process.env.GITHUB_RUN_ID || "?"} at ${new Date().toISOString()}. Files in src: ${fs.readdirSync("src").length}.`;
        if (/^\d+$/.test(n)) out("update_issue", { issue_number: Number(n), operation: "replace-island", body });
        else out("create_issue", { title: "Repository report", body });
      } else if (plan === "ask") {
        const n = Number(arg("ISSUE"));
        out("add_comment", { item_number: n, body: "**Question:** keep the old column in the table?\n\n- [ ] A. Keep it for one more version (recommended)\n- [ ] B. Remove it now\n\nAnswer with a comment: `A` or `B`." });
        out("add_labels", { item_number: n, labels: ["needs-owner"] });
        out("assign_to_user", { issue_number: n, assignees: ["andrade-filipe"] });
      } else if (plan === "label") {
        out("add_labels", { item_number: Number(arg("ISSUE")), labels: ["question"] });
      } else throw new Error(`unknown plan ${plan}`);
---
