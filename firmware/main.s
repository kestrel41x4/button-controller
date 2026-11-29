    .syntax unified
    .cpu cortex-m4
    .thumb

    .equ RCC_BASE,      0x40023800
    .equ RCC_AHB1ENR,   0x30
    .equ RCC_APB1ENR,   0x40

    .equ GPIOA_BASE,    0x40020000
    .equ GPIOB_BASE,    0x40020400
    .equ GPIOC_BASE,    0x40020800
    .equ GPIO_MODER,    0x00
    .equ GPIO_PUPDR,    0x0C
    .equ GPIO_IDR,      0x10
    .equ GPIO_BSRR,     0x18
    .equ GPIO_AFRL,     0x20

    .equ USART2_BASE,   0x40004400
    .equ USART_SR,      0x00
    .equ USART_DR,      0x04
    .equ USART_BRR,     0x08
    .equ USART_CR1,     0x0C

    .equ SYSTICK_BASE,  0xE000E010
    .equ STK_CTRL,      0x00
    .equ STK_LOAD,      0x04
    .equ STK_VAL,       0x08

    .equ CPU_HZ,        16000000
    .equ BAUD_BRR,      0x8B
    .equ DEBOUNCE_MS,   15
    .equ NUM_KEYS,      5
    .equ KEY_SIZE,      12

    .macro RMW base, off, clr, set
    ldr     r1, [\base, #\off]
    ldr     r2, =\clr
    bic     r1, r1, r2
    ldr     r2, =\set
    orr     r1, r1, r2
    str     r1, [\base, #\off]
    .endm

    .section .isr_vector, "a", %progbits
    .word   _estack
    .word   Reset_Handler
    .word   Default_Handler
    .word   Default_Handler
    .word   Default_Handler
    .word   Default_Handler
    .word   Default_Handler

    .text

    .type   Default_Handler, %function
Default_Handler:
    b       .

    .global Reset_Handler
    .type   Reset_Handler, %function
Reset_Handler:
    ldr     r0, =_sbss
    ldr     r1, =_ebss
    movs    r2, #0
1:  cmp     r0, r1
    bhs     2f
    strb    r2, [r0], #1
    b       1b
2:
    bl      clocks_init
    bl      gpio_init
    bl      usart2_init
    bl      systick_init

main_loop:
    bl      wait_1ms
    bl      scan_keys
    b       main_loop

    .type   clocks_init, %function
clocks_init:
    ldr     r0, =RCC_BASE
    ldr     r1, [r0, #RCC_AHB1ENR]
    orr     r1, r1, #0x7
    str     r1, [r0, #RCC_AHB1ENR]
    ldr     r1, [r0, #RCC_APB1ENR]
    orr     r1, r1, #(1 << 17)
    str     r1, [r0, #RCC_APB1ENR]
    ldr     r1, [r0, #RCC_APB1ENR]
    bx      lr

    .type   gpio_init, %function
gpio_init:
    ldr     r0, =GPIOA_BASE
    RMW     r0, GPIO_MODER, 0x00000FFF, 0x000004A0
    RMW     r0, GPIO_PUPDR, 0x00000FFF, 0x00000105
    RMW     r0, GPIO_AFRL,  0x0000FF00, 0x00007700

    ldr     r0, =GPIOB_BASE
    RMW     r0, GPIO_MODER, 0x00000003, 0x00000000
    RMW     r0, GPIO_PUPDR, 0x00000003, 0x00000001

    ldr     r0, =GPIOC_BASE
    RMW     r0, GPIO_MODER, 0x0000000C, 0x00000000
    RMW     r0, GPIO_PUPDR, 0x0000000C, 0x00000004
    bx      lr

    .type   usart2_init, %function
usart2_init:
    ldr     r0, =USART2_BASE
    ldr     r1, =BAUD_BRR
    str     r1, [r0, #USART_BRR]
    ldr     r1, =((1 << 13) | (1 << 3))
    str     r1, [r0, #USART_CR1]
    bx      lr

    .type   uart_send, %function
uart_send:
    ldr     r1, =USART2_BASE
1:  ldr     r2, [r1, #USART_SR]
    tst     r2, #(1 << 7)
    beq     1b
    str     r0, [r1, #USART_DR]
    bx      lr

    .type   systick_init, %function
systick_init:
    ldr     r0, =SYSTICK_BASE
    ldr     r1, =(CPU_HZ / 1000 - 1)
    str     r1, [r0, #STK_LOAD]
    movs    r1, #0
    str     r1, [r0, #STK_VAL]
    movs    r1, #5
    str     r1, [r0, #STK_CTRL]
    bx      lr

    .type   wait_1ms, %function
wait_1ms:
    ldr     r0, =SYSTICK_BASE
1:  ldr     r1, [r0, #STK_CTRL]
    tst     r1, #(1 << 16)
    beq     1b
    bx      lr

    .type   scan_keys, %function
scan_keys:
    push    {r4-r8, lr}
    ldr     r4, =key_table
    ldr     r5, =key_state
    movs    r6, #NUM_KEYS
    movs    r7, #0

next_key:
    ldr     r0, [r4, #0]
    ldr     r1, [r4, #4]
    ldr     r0, [r0, #GPIO_IDR]
    tst     r0, r1
    ite     eq
    moveq   r8, #1
    movne   r8, #0

    ldrb    r0, [r5, #0]
    cmp     r8, r0
    bne     differs
    movs    r0, #0
    strb    r0, [r5, #1]
    b       done_key

differs:
    ldrb    r0, [r5, #1]
    adds    r0, r0, #1
    cmp     r0, #DEBOUNCE_MS
    bhs     changed
    strb    r0, [r5, #1]
    b       done_key

changed:
    movs    r0, #0
    strb    r0, [r5, #1]
    strb    r8, [r5, #0]
    cmp     r8, #1
    bne     released
    ldrb    r0, [r4, #8]
    bl      uart_send
    b       done_key
released:
    ldrb    r0, [r4, #9]
    cbz     r0, done_key
    bl      uart_send

done_key:
    ldrb    r0, [r5, #0]
    orr     r7, r7, r0
    adds    r4, r4, #KEY_SIZE
    adds    r5, r5, #2
    subs    r6, r6, #1
    bne     next_key

    ldr     r0, =GPIOA_BASE
    cmp     r7, #0
    ite     ne
    movne   r1, #(1 << 5)
    moveq   r1, #(1 << 21)
    str     r1, [r0, #GPIO_BSRR]

    pop     {r4-r8, pc}

    .ltorg

    .section .rodata
    .align  2
key_table:
    .word   GPIOA_BASE, (1 << 0)
    .byte   'W', 'w', 0, 0
    .word   GPIOA_BASE, (1 << 1)
    .byte   'A', 'a', 0, 0
    .word   GPIOA_BASE, (1 << 4)
    .byte   'S', 's', 0, 0
    .word   GPIOB_BASE, (1 << 0)
    .byte   'D', 'd', 0, 0
    .word   GPIOC_BASE, (1 << 1)
    .byte   ' ', 0, 0, 0

    .bss
    .align  2
key_state:
    .space  NUM_KEYS * 2
