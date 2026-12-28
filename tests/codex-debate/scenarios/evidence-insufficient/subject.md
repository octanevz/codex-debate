# Position: the parts catalog is ready for the import

1. `export/parts.csv` holds 12,000 parts, one per line after the header.
2. No part number occurs twice in it.
3. We import the file on Monday; if the import fails, it is rolled back and repeated.
