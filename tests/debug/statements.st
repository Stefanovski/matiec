FUNCTION Increment : DINT
VAR_INPUT
    Value : DINT;
END_VAR

Increment := Value + 1;
END_FUNCTION

FUNCTION_BLOCK FB_COUNTER
VAR_INPUT
    Enable : BOOL;
END_VAR
VAR_OUTPUT
    Value : DINT;
END_VAR

IF Enable THEN
    Value := Value + 1;
    RETURN;
ELSE
    Value := 0;
END_IF;
END_FUNCTION_BLOCK

PROGRAM EXERCISE
VAR
    Counter : DINT;
    Index : DINT;
    Enabled : BOOL;
    Values : ARRAY [0..2] OF DINT;
    CounterBlock : FB_COUNTER;
END_VAR

Counter := Increment(Counter);
CounterBlock(Enable := Enabled);

IF Counter < 0 THEN
    Counter := 0;
ELSIF Counter = 0 THEN
    Enabled := TRUE;
ELSE
    Enabled := FALSE;
END_IF;

CASE Counter OF
    0: Enabled := FALSE;
    1..10: Enabled := TRUE;
ELSE
    Counter := 0;
END_CASE;

FOR Index := 0 TO 2 DO
    Values[Index] := Index;
    IF Index = 1 THEN
        CONTINUE;
    END_IF;
    IF Index = 2 THEN
        EXIT;
    END_IF;
END_FOR;

WHILE Counter < 5 DO
    Counter := Counter + 1;
    EXIT;
END_WHILE;

REPEAT
    Counter := Counter - 1;
UNTIL Counter = 0
END_REPEAT;
END_PROGRAM
