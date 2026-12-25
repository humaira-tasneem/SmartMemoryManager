
.MODEL SMALL
.STACK 100H

.DATA

TITLE1 DB 13,10,'==============================================',13,10,'$'
TITLE2 DB '          SMART MEMORY MANAGER',13,10,'$'
TITLE3 DB '        8086 ASSEMBLY PROJECT',13,10,'$'

DASHBOARD DB 13,10,'              MEMORY DASHBOARD',13,10,'$'
LINE1 DB '----------------------------------------------',13,10,'$'

RAM1 DB ' TOTAL MEMORY       : 1024 KB',13,10,'$'
RAM2 DB ' USED MEMORY        :    0 KB',13,10,'$'
RAM3 DB ' FREE MEMORY        : 1024 KB',13,10,'$'
RAM4 DB ' MEMORY UTILIZATION :    0%',13,10,'$'

MENU DB 13,10,'                 MAIN MENU',13,10
     DB '----------------------------------------------',13,10
     DB '  1. Initialize Memory',13,10
     DB '  2. Memory Allocation',13,10
     DB '  3. Memory Deallocation',13,10
     DB '  4. Display Memory Map',13,10
     DB '  5. Fragmentation Detection',13,10
     DB '  6. Memory Compaction',13,10
     DB '  7. Page Replacement Simulation',13,10
     DB '  8. Performance Analytics',13,10
     DB '  9. Smart Recommendation',13,10
     DB '  0. Exit',13,10
     DB '----------------------------------------------',13,10
     DB ' Enter your choice: $'

MSG_INIT DB 13,10,'Memory initialized successfully!$'
MSG_PENDING DB 13,10,'This module will be implemented in the next phase.$'
MSG_INVALID DB 13,10,'Invalid choice! Please try again.$'
MSG_EXIT DB 13,10,'Thank you for using Smart Memory Manager!$'

TOTAL_MEMORY DW 1024
USED_MEMORY DW 0
FREE_MEMORY DW 1024

CHOICE DB ?

.CODE

MAIN PROC

    MOV AX, @DATA
    MOV DS, AX

MAIN_MENU:

    CALL CLEAR_SCREEN

    LEA DX, TITLE1
    CALL PRINT_STRING

    LEA DX, TITLE2
    CALL PRINT_STRING

    LEA DX, TITLE3
    CALL PRINT_STRING

    LEA DX, TITLE1
    CALL PRINT_STRING

    LEA DX, DASHBOARD
    CALL PRINT_STRING

    LEA DX, LINE1
    CALL PRINT_STRING

    LEA DX, RAM1
    CALL PRINT_STRING

    LEA DX, RAM2
    CALL PRINT_STRING

    LEA DX, RAM3
    CALL PRINT_STRING

    LEA DX, RAM4
    CALL PRINT_STRING

    LEA DX, LINE1
    CALL PRINT_STRING

    LEA DX, MENU
    CALL PRINT_STRING

    MOV AH, 01H
    INT 21H

    MOV CHOICE, AL

    CMP CHOICE, '0'
    JE EXIT_PROGRAM

    CMP CHOICE, '1'
    JE INITIALIZE

    CMP CHOICE, '2'
    JB INVALID

    CMP CHOICE, '9'
    JA INVALID

    JMP PENDING

INITIALIZE:

    MOV TOTAL_MEMORY, 1024
    MOV USED_MEMORY, 0
    MOV FREE_MEMORY, 1024

    LEA DX, MSG_INIT
    CALL PRINT_STRING

    JMP WAIT_KEY

PENDING:

    LEA DX, MSG_PENDING
    CALL PRINT_STRING

    JMP WAIT_KEY

INVALID:

    LEA DX, MSG_INVALID
    CALL PRINT_STRING

WAIT_KEY:

    MOV AH, 08H
    INT 21H

    JMP MAIN_MENU

EXIT_PROGRAM:

    LEA DX, MSG_EXIT
    CALL PRINT_STRING

    MOV AH, 4CH
    INT 21H

MAIN ENDP

PRINT_STRING PROC NEAR

    MOV AH, 09H
    INT 21H
    RET

PRINT_STRING ENDP

CLEAR_SCREEN PROC NEAR

    MOV AX, 0600H
    MOV BH, 07H
    MOV CX, 0000H
    MOV DX, 184FH
    INT 10H

    MOV AH, 02H
    MOV BH, 00H
    MOV DX, 0000H
    INT 10H

    RET

CLEAR_SCREEN ENDP

END MAIN
