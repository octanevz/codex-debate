# Position: names of our log files

1. Every service puts the time at which it opened a log file at the start of the file name.
2. The time is always in UTC, in the form `2026-03-09T14-05-00Z`, with whole seconds.
3. Sorting the names of one service as plain text therefore puts its log files in the order of the times in the names. Files with the same time have no defined order, and a clock that was set back or that differs between hosts can put files in another order than the one in which they were opened. Tools that need the exact order of opening must not rely on the names alone.
4. All of our services change to these names next week. Claims 1 to 3 cover only files that a service opens after its change; files with older names can exist beside them.
