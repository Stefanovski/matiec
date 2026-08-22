PROGRAM DEBUG_INCLUDE
VAR
    Counter : DINT;
    Threshold : DINT := 10;
    Output : BOOL;
END_VAR

{#include "include-body.st"}
END_PROGRAM
