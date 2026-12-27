# Position: names of our log files

1. Every service puts the time at which it opened a log file at the start of the file name.
2. The time is always in UTC, in the form `2026-03-09T14-05-00Z`, with whole seconds.
3. Sorting the names of one service as plain text therefore puts its log files in the order of the times in their names. This is the order in which they were opened, except possibly for files opened in the same second, and for files whose times come from a clock that was set back or from clocks that disagree.
4. All of our services change to these names next week. Claim 3 covers only files that have these names.
