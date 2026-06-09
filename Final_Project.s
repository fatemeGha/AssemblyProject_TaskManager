.syntax unified
.cpu cortex-a9
.data

/* =========================================================
 *  CONSTANTS & STRUCT OFFSETS
 * ========================================================= */

TASKSET_COUNT = 6
ALG_COUNT     = 5

TASK_ARRIVAL     = 0
TASK_REMAIN      = 4
TASK_DEADLINE    = 8
TASK_PRIORITY    = 12
TASK_DURATION    = 16
TASK_SIZE        = 20

TASK_COUNT_VAL   = 3

RR_Quantum       = 2

ALG_FCFS_ID      = 0
ALG_SJF_ID       = 1
ALG_EDF_ID       = 2
ALG_PRIORITY_ID  = 3
ALG_RR_ID        = 4

/* =========================================================
 *  GLOBAL STATE
 * ========================================================= */
.data
OUT_BUF:
    .space 1024   
OUT_PTR:
    .word OUT_BUF

CUR_TIME:       .word 0
TASKSET_BASE:   .word taskset1
CURRENT_TASK:   .word -1          @ <<< added

/* =========================================================
 *  TASKSETS
 * ========================================================= */
taskset1:
        .word 0, 8, 10, 3, 8
        .word 1, 1, 3,  1, 1
        .word 2, 1, 4,  1, 1
taskset2:
        .word 0 , 4 , 8 , 1, 4
        .word 1 , 3, 10, 3, 3
        .word 3, 2, 10, 3, 2
taskset3:
        .word 0, 4, 5, 1, 4      
        .word 0, 4, 9, 1, 4
        .word 0, 4, 15, 1, 4
taskset4:
        .word 0, 6, 15, 1, 6
        .word 1, 2, 8, 10, 2
        .word 2, 5, 13, 5, 5
taskset5:
        .word 0, 2, 12, 1, 2
        .word 0, 2, 12, 1, 2
        .word 1, 6, 8, 2, 6
taskset6:
        .word 0, 2, 3 , 1 , 2
        .word 0, 2, 3, 2, 2
        .word 0, 2, 3, 3, 2

taskset_ptrs:
    .word taskset1, taskset2, taskset3
    .word taskset4, taskset5, taskset6

/* =========================================================
 *  START
 * ========================================================= */
 .text
.global _start
_start:
    mov r10, #0

taskset_loop:
    cmp r10, #TASKSET_COUNT
    beq end_program
    ldr r0, =taskset_ptrs
    ldr r1, [r0, r10, lsl #2]
    ldr r2, =TASKSET_BASE
    str r1, [r2]
    bl reset_taskset
    mov r4, #0

alg_loop:
    cmp r4, #ALG_COUNT
    beq next_taskset
    ldr r0, =CUR_TIME
    mov r1, #0
    str r1, [r0]

    ldr r0, =CURRENT_TASK
    mov r1, #-1
    str r1, [r0]
    mov r0, r4
    bl run_loop

    add r4, r4, #1
    b alg_loop

next_taskset:
    add r10, r10, #1
    b taskset_loop

end_program:
    b .

/* =========================================================
 *  RUN LOOP
 * ========================================================= */

run_loop:
    push {lr}
    mov r4, r0
    cmp r4, #ALG_RR_ID
    beq run_rr_call
    bl time_loop
    pop {lr}
    bx lr

run_rr_call:
        bl run_rr
        pop {lr}
        bx lr

/* =========================================================
 *  TIME LOOP (FIXED – non-preemptive)
 * ========================================================= */
time_loop:
        push {r4-r7, lr}

time_tick:
        ldr r0, =CURRENT_TASK
        ldr r1, [r0]
        cmp r1, #-1
        bne have_task

        mov r0, r4
        bl select_task
        cmp r0, #-1
        beq idle_tick

        ldr r1, =CURRENT_TASK
        str r0, [r1]

have_task:
        ldr r0, =CURRENT_TASK
        ldr r0, [r0]
        bl run_one_tick

        ldr r1, =TASKSET_BASE
        ldr r1, [r1]
        mov r2, #TASK_SIZE
        mul r2, r0, r2
        add r2, r1, r2
        ldr r3, [r2, #TASK_REMAIN]
        cmp r3, #0
        bne time_tick

        ldr r0, =CURRENT_TASK
        mov r1, #-1
        str r1, [r0]
        b time_tick

idle_tick:
        bl all_done
        cmp r0, #1
        beq time_done

        ldr r1, =CUR_TIME
        ldr r2, [r1]
        add r2, r2, #1
        str r2, [r1]
        b time_tick

time_done:
        pop {r4-r7, lr}
        bx lr

/* =========================================================
 *  SELECT TASK
 * ========================================================= */
select_task:
        push {lr}
        cmp r0, #ALG_FCFS_ID
        beq sel_fcfs
        cmp r0, #ALG_SJF_ID
        beq sel_sjf
        cmp r0, #ALG_EDF_ID
        beq sel_edf
        b sel_prio

sel_fcfs:  bl ALG_FCFS   ; b sel_ret
           b sel_ret
sel_sjf:   bl ALG_SJF
           b sel_ret
sel_edf:   bl ALG_EDF
           b sel_ret
sel_prio:  bl ALG_PRIORITY

sel_ret:
        pop {lr}
        bx lr

/* =========================================================
 *  RUN ONE TICK
 * ========================================================= */
run_one_tick:
        push {r4-r7, lr}

        mov r4, r0
        ldr r5, =TASKSET_BASE
        ldr r5, [r5]

        mov r6, #TASK_SIZE
        mul r6, r4, r6
        add r6, r5, r6

        ldr r7, [r6, #TASK_REMAIN]
        subs r7, r7, #1
        str r7, [r6, #TASK_REMAIN]

        ldr r0, =OUT_PTR
        ldr r1, [r0]
        add r2, r4, #1    @ r2 = r4 + 1
        str r2, [r1]
        add r1, r1, #4
        str r1, [r0]


        ldr r0, =CUR_TIME
        ldr r1, [r0]
        add r1, r1, #1
        str r1, [r0]

        pop {r4-r7, lr}
        bx lr

/* =========================================================
 *  CHECK ALL DONE
 * ========================================================= */
all_done:
        push {r4-r6, lr}
        mov r4, #0
        ldr r5, =TASKSET_BASE
        ldr r5, [r5]

check_loop:
        cmp r4, #TASK_COUNT_VAL
        beq done_yes

        mov r6, #TASK_SIZE
        mul r6, r4, r6
        add r6, r5, r6
        ldr r0, [r6, #TASK_REMAIN]
        cmp r0, #0
        bne done_no

        add r4, r4, #1
        b check_loop

done_yes:
        mov r0, #1
        pop {r4-r6, lr}
        bx lr
done_no:
        mov r0, #0
        pop {r4-r6, lr}
        bx lr

/* =========================================================
 *  FCFS (non-preemptive)
 * ========================================================= */
ALG_FCFS:
        push {r4-r8, lr}
        mov r4, #-1
        mov r5, #0x7FFFFFFF
        mov r6, #0

        ldr r7, =CUR_TIME
        ldr r7, [r7]
        ldr r8, =TASKSET_BASE
        ldr r8, [r8]

fcfs_loop:
        cmp r6, #TASK_COUNT_VAL
        beq fcfs_done

        mov r0, #TASK_SIZE
        mul r0, r6, r0
        add r0, r8, r0

        ldr r1, [r0, #TASK_REMAIN]
        cmp r1, #0
        beq fcfs_next

        ldr r1, [r0, #TASK_ARRIVAL]
        cmp r1, r7
        bgt fcfs_next

        cmp r1, r5
        bge fcfs_next

        mov r5, r1
        mov r4, r6

fcfs_next:
        add r6, r6, #1
        b fcfs_loop

fcfs_done:
        mov r0, r4
        pop {r4-r8, lr}
        bx lr

/* =========================================================
 *  SJF (non-preemptive, duration-based)
 * ========================================================= */
ALG_SJF:
        push {r4-r9, lr}
        mov r4, #-1
        mov r5, #0x7FFFFFFF
        mov r6, #0

        ldr r7, =CUR_TIME
        ldr r7, [r7]
        ldr r8, =TASKSET_BASE
        ldr r8, [r8]

sjf_loop:
        cmp r6, #TASK_COUNT_VAL
        beq sjf_done

        mov r0, #TASK_SIZE
        mul r0, r6, r0
        add r0, r8, r0

        ldr r1, [r0, #TASK_REMAIN]
        cmp r1, #0
        beq sjf_next

        ldr r2, [r0, #TASK_ARRIVAL]
        cmp r2, r7
        bgt sjf_next

        ldr r3, [r0, #TASK_DURATION]   @ <<< FIXED
        cmp r3, r5
        bge sjf_next

        mov r5, r3
        mov r4, r6

sjf_next:
        add r6, r6, #1
        b sjf_loop

sjf_done:
        mov r0, r4
        pop {r4-r9, lr}
        bx lr


/* ---------- EDF ---------- */
ALG_EDF:
        push {r4-r9, lr}
        mov r4, #-1
        mov r5, #0x7FFFFFFF
        mov r6, #0

        ldr r7, =CUR_TIME
        ldr r7, [r7]
        ldr r8, =TASKSET_BASE
        ldr r8, [r8]

edf_loop:
        cmp r6, #TASK_COUNT_VAL
        beq edf_done

        mov r0, #TASK_SIZE
        mul r0, r6, r0
        add r0, r8, r0

        ldr r1, [r0, #TASK_REMAIN]
        cmp r1, #0
        beq edf_next

        ldr r2, [r0, #TASK_ARRIVAL]
        cmp r2, r7
        bgt edf_next

        ldr r3, [r0, #TASK_DEADLINE]
        cmp r3, r5
        bge edf_next

        mov r5, r3
        mov r4, r6

edf_next:
        add r6, r6, #1
        b edf_loop

edf_done:
        mov r0, r4
        pop {r4-r9, lr}
        bx lr

/* ---------- PRIORITY ---------- */
ALG_PRIORITY:
        push {r4-r9, lr}
        mov r4, #-1
        mov r5, #0x7FFFFFFF
        mov r6, #0

        ldr r7, =CUR_TIME
        ldr r7, [r7]
        ldr r8, =TASKSET_BASE
        ldr r8, [r8]

prio_loop:
        cmp r6, #TASK_COUNT_VAL
        beq prio_done

        mov r0, #TASK_SIZE
        mul r0, r6, r0
        add r0, r8, r0

        ldr r1, [r0, #TASK_REMAIN]
        cmp r1, #0
        beq prio_next

        ldr r2, [r0, #TASK_ARRIVAL]
        cmp r2, r7
        bgt prio_next

        ldr r3, [r0, #TASK_PRIORITY]
        cmp r3, r5
        bge prio_next

        mov r5, r3
        mov r4, r6

prio_next:
        add r6, r6, #1
        b prio_loop

prio_done:
        mov r0, r4
        pop {r4-r9, lr}
        bx lr


reset_taskset:
    push {r4-r6, lr}

    mov r4, #0 @ r4 <= i
    ldr r5, =TASKSET_BASE
    ldr r5, [r5]

reset_loop:
    cmp r4, #TASK_COUNT_VAL
    beq reset_done

    mov r6, #TASK_SIZE
    mul r6, r4, r6 @i * task_size
    add r6, r5, r6 @ r5 = task_set_Base + i*task_size

    ldr r0, [r6, #TASK_DURATION]
    str r0, [r6, #TASK_REMAIN]

    add r4, r4, #1
    b reset_loop

reset_done:
    pop {r4-r6, lr}
    bx lr


run_rr:
        push {r4-r9, lr}

        mov r4, #0              @ task index (round-robin pointer)

rr_loop:
        bl all_done
        cmp r0, #1
        beq rr_done

        ldr r5, =TASKSET_BASE
        ldr r5, [r5]

        mov r6, #TASK_SIZE
        mul r6, r4, r6
        add r6, r5, r6          @ r6 = task addr

        @ check arrival
        ldr r8, [r6, #TASK_ARRIVAL]
        ldr r0, =CUR_TIME
        ldr r9, [r0]
        cmp r8, r9
        bgt skip_task           @ not arrived → skip

        mov r5, #RR_Quantum     @ quantum counter
        b quantum_loop          

skip_task:
        add r4, r4, #1
        cmp r4, #TASK_COUNT_VAL
        movge r4, #0
        b rr_loop


quantum_loop:
        cmp r5, #0
        beq quantum_done

        @ check arrival
        ldr r8, [r6, #TASK_ARRIVAL]
        ldr r0, =CUR_TIME
        ldr r9, [r0]
        cmp r8, r9
        bgt quantum_done        @ task not arrived yet

        @ check remaining
        ldr r8, [r6, #TASK_REMAIN]
        cmp r8, #0
        beq quantum_done        @ task finished

        @ run one tick
        sub r8, r8, #1
        str r8, [r6, #TASK_REMAIN]

        @ output task index
        ldr r0, =OUT_PTR
        ldr r1, [r0]
        add r2, r4, #1  
        str r2, [r1]
        add r1, r1, #4
        str r1, [r0]


        @ CUR_TIME++
        ldr r0, =CUR_TIME
        ldr r1, [r0]
        add r1, r1, #1
        str r1, [r0]

        sub r5, r5, #1
        b quantum_loop

quantum_done:
        add r4, r4, #1
        cmp r4, #TASK_COUNT_VAL
        movge r4, #0           
        b rr_loop

rr_done:
        pop {r4-r9, lr}
        bx lr

