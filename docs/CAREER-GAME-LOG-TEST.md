# Career game log: iPhone acceptance checks

Use an unsigned Debug build in a disposable portrait iPhone simulator. Do not import a real save or reset a personal device. This checks presentation; Linux core tests cover ordering, year grouping and save decoding separately.

1. Start a fictional career and accept an offer. In **Games & offers**, confirm the empty log says where played and simulated games will appear. With one year of results the year picker stays hidden, but the game-source filter is available.
2. Complete one match and simulate another. Confirm the newest game appears first, both have the correct source label, and each score and stat line matches the recorded result. Note one distinctive score from Year 1.
3. Use an isolated fixture with at least two recorded years, or finish Year 1 by simulating rounds and record a Year 2 result. Compare **All years**, **Year 1**, and **Year 2**; the selection is marked, each filter excludes the other year, and each list keeps newest-first order. Within Year 2, change the source to **Played only** or **Simulated only** and confirm the two filters combine. Try a combination with no matches, then use **Clear filters**. Switch between My player and Games & offers and confirm the selected filters remain.
4. Put the simulator at its largest Accessibility Text Size and repeat with a long opponent name. Score and stats should stack under the opponent rather than compete for horizontal space. With VoiceOver available on a disposable device, verify focus lands on one game row at a time and reads win/loss, score, points, rebounds, and assists without relying on abbreviations.
5. Restart with the same test career. Verify the recorded games and year summaries are unchanged. Delete only the disposable test career and create another; the old filter and results should not carry over.

Record the tested commit, simulator model and OS, text-size setting, and whether VoiceOver was actually used. Label illustrations separately from simulator captures. This checklist is not proof of a passed test.
