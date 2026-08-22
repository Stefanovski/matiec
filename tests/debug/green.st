PROGRAM MAIN
VAR
    Counter : DINT;
    Threshold : DINT := 10;
    Output : BOOL;
END_VAR

Counter := Counter + 1;

IF Counter >= Threshold THEN
    Output := TRUE;
ELSE
    Output := FALSE;
END_IF;
END_PROGRAM
