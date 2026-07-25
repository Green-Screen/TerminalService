# Terminal Service
### Current Version: V 2.0.0

## [**Documentation**]()

## What is TerminalService?
TerminalService is a remote event wrapper built for security, it works as a drop in passive anti-lag-exploit as well as an self sufficent remote event replacement.


## Warnings
### **Make sure you set UseNewLuauTypeSolver to enabled in workspace properties to get proper intellisense**

**Due to the experimental status of the type solver sometimes intellisense will not be available due to the complex tupe casting and packing enviorment**



### **Features:**

-   UUID codes generated per event and are different for every player.
-   Hides remote events\functions from client when not in use "Prevents exploiters from listening"
-   Remote function timeouts.
-   Thread Pooling.
-   Event Based.
-   Ran Internally based on RunContext.
-   Options for bi-Directional events.
-   Easy Logging for error codes using Analytics Service
-   Replication is automatic and done internally
-   Custom Event Types and type check abillity "ClassName".
-   Allows for multiple listners of a remote event "Not functions"
-   Fully Type annotated with autofill.
-   Built in security functions to prevent exploiters from manipulating.
-   Maintains the same functionallity of remote events/function + MORE!!

### **Changelog:**

-   Rewritten for optimization.
-   Redid passive logic for anti lag exploit protections
-   Added to [wally Global](https://wally.run/package/green-screen/terminalservice)
-   Fixed memory leak if functions dont end within the timeout time limit
-   Timeout protection changed to be scheduler based instead of frame based.

**_This module is still in testing and is not yet ready for production usage_**
