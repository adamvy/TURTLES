    adr x11, saved_page
    str x9, [x11]
    mov w0, #40
    str w0, [x9,#40]
    mov w0, #4096
    str w0, [x9,#52]
    str w0, [x9,#72]
    stp w0, w0, [x9,#88]
    mov w0, #1
    str w0, [x9,#60]
    mov w0, #2
    str w0, [x9,#80]
    mov w0, #32
    str w0, [x9,#76]
    mov w0, #128
