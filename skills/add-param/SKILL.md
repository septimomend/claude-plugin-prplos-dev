---
name: add-param
description: Add parameter to the appropriate ODL file depending on the given parameter path. Use when asking to add some new ODL parameter with specific parameter type.
context: fork
---

When adding parameter:

1. Use $ARGUMENTS[N] for $0 as parameter and $1 as parameter type
2. Add the parameter to the correct .odl file
2. Add getter/setter in the C handler
3. Update the component README with the new parameter
