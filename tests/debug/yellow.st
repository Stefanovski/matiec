FUNCTION_BLOCK FB_PUMP
VAR_INPUT
    Enable : BOOL;
END_VAR
VAR
    Counter : DINT;
END_VAR

IF Enable THEN
    Counter := Counter + 1;
END_IF;
END_FUNCTION_BLOCK

FUNCTION_BLOCK FB_GROUP
VAR
    Pump : FB_PUMP;
END_VAR

Pump(Enable := TRUE);
END_FUNCTION_BLOCK

TYPE PUMP_CONFIG : STRUCT
    Limit : DINT;
END_STRUCT;
END_TYPE

PROGRAM MAIN
VAR
    Pump1 : FB_PUMP;
    Pump2 : FB_PUMP;
    Group1 : FB_GROUP;
    Values : ARRAY[0..1] OF DINT;
    Config : PUMP_CONFIG;
END_VAR

Pump1(Enable := TRUE);
Pump2(Enable := TRUE);
Group1();
Values[0] := Pump1.Counter;
Config.Limit := Values[0];
END_PROGRAM

CONFIGURATION Config0
    RESOURCE Res0 ON PLC
        TASK task0(INTERVAL := T#10ms, PRIORITY := 1);
        PROGRAM instance0 WITH task0 : MAIN;
    END_RESOURCE
END_CONFIGURATION
