# Delivery of the rate service

1. The service loads its settings from a plain text file with one `name=value` pair per line.
2. No module runs input as code.
3. The rate tables in `tables/` are data only; no module changes them at run time.
