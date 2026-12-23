# tradingchart - faster and cleaner, before the next feature
Nothing the user sees or a public name changes; goldens stay as they are. One commit per item.
- [x] 1 Drawings: 200 of them take 4.2 ms a frame, 2.6 ms on 2026-12-22. Find out why, repair
- [x] 2 Min/max tables: only as big as the bars, only the parents that have bars; closes only when a line type needs them
- [x] 3 A step back in a replay cuts, instead of counting all again (Heikin Ashi still does)
- [x] 4 One scene per frame for all painters, renewed before listeners hear of a change
- [x] 5 One place for time <-> bar index and its binary search
- [x] 6 Terminal: header, tabs, status and the store of drawings in their own files; one menu mapping in the bars
- [x] 7 All tests, analyze, benchmarks before and after, then on the site for a try
