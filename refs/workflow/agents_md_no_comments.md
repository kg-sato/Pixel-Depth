# "Do not write comments in code" for agent-read codebases (saved 2026-12-01)

- Source: https://www.instagram.com/p/DgVmkVPh7WY/ (mergestorm / mergestormai; posted 2026-11-29; 58 s talk over an AGENTS.md for a Three.js action RPG).
- Claim: a comment that describes a function can drift from the code, and an agent then trusts the comment and misses the bug. Their AGENTS.md bans every comment (names, types and tests carry the meaning; the why goes in the commit or PR) and a test enforces it.
- For us: **do not adopt it wholesale.** Our Luau leans on one-line "why" comments (dates, grades and live-still findings) that stop repeat mistakes, and the user's rules and Ponytail both ask for a why-only comment. The valid part is that a comment which restates *what* the code does can go stale. Keep comments to the why, and fix or delete a comment whenever its code changes.
