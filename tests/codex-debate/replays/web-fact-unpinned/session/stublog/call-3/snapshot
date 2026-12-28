# Position: names of our log files

1. Every service puts the time at which it opened a log file at the start of the file name.
2. The time is always in UTC, in the form `2026-03-09T14-05-00Z`, with whole seconds.
3. Sorting the names of one service that have this form as plain text therefore puts its log files in the order of the times in their names. This is the order in which they were opened, with two exceptions: the names do not show which of two files opened in the same second came first, and the order can be wrong if a clock was set back or if the service runs on machines whose clocks differ.
4. All of our services change to these names next week.
