# Learning with AI tools

AI chat apps and coding tools can write most of the SQL in this course in seconds. That makes them good tutors and bad substitutes: at an interview, or when a query is wrong at work, you need the knowledge in your own head. You don't need any AI tool to finish this course, and you never need to pay for one.

**The short version:** try first, ask for hints rather than answers, never paste secrets, and never keep a query you can't explain.

## Why try by yourself first

Anthropic, the company that makes Claude, [tested this](https://www.anthropic.com/research/AI-assistance-coding-skills) in a study published in January 2026. It gave 52 mostly junior developers a small job using a Python library they didn't know. One group could use an AI assistant; the other couldn't. In a quiz straight afterwards, the AI group averaged 50% and the group that coded by hand averaged 67%. The AI group finished about two minutes sooner, a gap too small to rule out chance.

How people used the AI mattered. Those who handed the work over scored under 40% on average. Those who asked for explanations, or asked questions about the ideas, scored 65% or more.

Don't read too much into it: it was one small study of one library (Trio), with only a few people in each style of use, and the quiz tested what they knew that day, not months later. It wasn't about SQL. But it fits what this course asks of you: write it, run it, get it wrong, fix it.

So give each task a real try, say 15 minutes. Read the error and the day's "When you're stuck" section. Then ask.

## Good questions, and ones that cheat you

| Ask this | Because |
|---|---|
| "Explain this error in plain words, but don't fix my query: `ERROR 1055 ... isn't in GROUP BY`." | you learn to read the error (Day 9) |
| "Here's my query and what I expected. Give me one hint, not the answer." | the last step stays yours |
| "What rows could I add that would break this query?" | that's what the tests do when they change the data |
| "What's the difference between `WHERE` and `HAVING`? Use a different example from my task." | you get the idea, not the solution |
| "Quiz me on `LEFT JOIN`, one question at a time. Wait for my answer." | remembering is what makes it stick |
| "Here's my working query. What would a reviewer say?" | you've already done the thinking |

These feel quick but teach you little:

- "Write the query for this task", before you've tried.
- Pasting every error and copying every fix until the tests go green.
- "Is this right?" Run the tests instead. They compare your rows with the right ones; a chat app can only give an opinion.

If you do take an answer from an AI, treat it like the `solution/` folder: read it, close it, write your own from memory.

## The tools

Plans change often, so this table has no prices or limits: follow the links. Checked on 29 December 2026.

| Tool | What it is | Free or paid |
|---|---|---|
| A chat app, such as [Claude](https://claude.ai) or [ChatGPT](https://chatgpt.com) | You type or paste questions. It can't see your files unless you share them. | Both have a free version, which is enough for this course |
| [Claude Code](https://code.claude.com/docs/en/setup) | A coding tool that reads and edits files and runs commands in your folder. | Paid: a paid Claude plan or a Console account (pay for what you use). Not in the free Claude plan. |
| [Codex](https://help.openai.com/en/articles/11369540-using-codex-with-your-chatgpt-plan) | OpenAI's coding tool. | Included with free ChatGPT, says that page. The [pricing page](https://learn.chatgpt.com/docs/pricing) lists only the desktop app under Free, so we can't tell whether the terminal version is covered. |
| [GitHub Copilot](https://docs.github.com/en/copilot/get-started/plans) | GitHub's assistant, in your editor and in the terminal. | A limited free version, and a free plan for verified students |
| [OpenCode](https://opencode.ai/docs/) | An open source coding tool that connects to an AI model you choose. | The tool is free. The model you connect may not be. |

**Using Claude Code?** It has a [Learning style](https://code.claude.com/docs/en/output-styles) that leaves some pieces for you to write, marked `TODO(human)`. Turn it on with `/output-style Learning`.

**The instruction file.** Coding tools look for a file of instructions in the folder. Ours is [AGENTS.md](AGENTS.md) (`CLAUDE.md` points Claude Code to it). It asks the tool to be a tutor: hints first, no peeking in `solution/`. That's a request, not a lock: the tool may not always follow it. If it starts writing your answer, stop it and say "hint only". A chat app never sees the file, so tell it yourself: "Be my tutor. Give one hint at a time and don't write the answer."

## What never to paste

- **Passwords, keys and `.env` files.** What you paste goes to another company's computers. If it happens, change the password or key straight away.
- **Real people's rows**: names, phone numbers, ID numbers, M-Pesa messages. They didn't agree to it, and Kenya's Data Protection Act protects them.

The AI doesn't need them. Give it the table definitions (`SHOW CREATE TABLE shops;` in MySQL, `\d shops` in `psql`) and two or three made-up rows.

A coding tool can open files without you pasting anything, so don't start one in a folder that holds real secrets or real data.

## Never let it change a real database

A coding tool can run commands, so it can run `DELETE` with no `WHERE`. Only let it near:

- **a practice copy** with made-up data, like the databases `tools/devdb.sh up` starts. If you've made a `.env` file, check that it doesn't point at a real server: the course's commands go wherever it says.
- **a role that can only read**, if it must look at anything else. In PostgreSQL:

```sql
CREATE ROLE ai_reader LOGIN;             -- on a real server, give it a password too
GRANT SELECT ON ALL TABLES IN SCHEMA public TO ai_reader;
```

A `DELETE` from that role fails with `permission denied`. [Day 25](phase-2-many-tables/day-025-who-can-see-what/README.md) does this in MySQL, and [Day 94](phase-8-expert/day-094-lock-it-down/README.md) goes further, down to single columns and rows. A read-only role still *reads*, so it doesn't make real people's data safe to share.

## Checking what it gives you

An AI's answer can look tidy, come with a confident explanation, and be wrong. Before you keep any of it:

1. **Read every line.** Say what each one does. Look up any function you don't know in the official manual.
2. **Check that it's for the right database.** `IFNULL` and `GROUP_CONCAT` work in MySQL, but PostgreSQL says the function `does not exist`: it has `COALESCE` and `string_agg`. The same error can mean the AI made the function up. Say "MySQL 8.4" or "PostgreSQL 17" in your question.
3. **Run it on changed data.** Add a tie, a `NULL`, a row with nothing to match it, an empty table. A query can be right today by luck. The day's tests do this too.
4. **Check that it did only what you asked.** No extra columns, no changed tables, no edited tests.
5. **Can't explain it? Don't keep it.** Ask about the part you don't follow, or write it a simpler way.

[Day 97](phase-8-expert/day-097-portfolio-the-sql-interview/README.md#check-an-ais-answer) has an exercise in exactly this.

## Sources

Opened on 29 December 2026:

- Anthropic, [How AI assistance impacts the formation of coding skills](https://www.anthropic.com/research/AI-assistance-coding-skills)
- Claude Code: [setup](https://code.claude.com/docs/en/setup), [instruction files](https://code.claude.com/docs/en/memory), [output styles](https://code.claude.com/docs/en/output-styles)
- OpenAI: [Codex with your ChatGPT plan](https://help.openai.com/en/articles/11369540-using-codex-with-your-chatgpt-plan), [pricing](https://learn.chatgpt.com/docs/pricing), [AGENTS.md](https://learn.chatgpt.com/docs/agent-configuration/agents-md)
- GitHub: [Copilot plans](https://docs.github.com/en/copilot/get-started/plans), [custom instructions](https://docs.github.com/en/copilot/concepts/prompting/response-customization)
- OpenCode: [introduction](https://opencode.ai/docs/), [rules](https://opencode.ai/docs/rules/)

We read what these pages say. We haven't tested how each tool behaves with this course.
