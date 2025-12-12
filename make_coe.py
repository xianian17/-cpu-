# 这就是上面那 15 条指令的机器码
words = [
    0x00100793,
    0x04A7F663,
    0xFF010113,
    0x00112623,
    0x00812423,
    0x00912223,
    0x00050413,
    0xFFF50513,
    0x00000317,
    0xFE0300E7,
    0x00050493,
    0xFFE40513,
    0x00000317,
    0xFD0300E7,
    0x00A48533,
    0x00C12083,
    0x00812403,
    0x00412483,
    0x01010113,
    0x00008067,
    0x00100513,
    0x00008067

]

# 如果你想把 ROM 填满到某个深度，比如 1024 字，下面可以补零：
# ROM_DEPTH = 256  # 比如 256 条指令；不需要的话可以删掉这个补零部分
# if len(words) < ROM_DEPTH:
#     words = words + [0x00000013] * (ROM_DEPTH - len(words))
#     # 这里补的是 "addi x0,x0,0" (nop)，也可以改成 0

with open("E:/cpu/test_prog2.coe", "w") as f:
    f.write("MEMORY_INITIALIZATION_RADIX=16;\n")
    f.write("MEMORY_INITIALIZATION_VECTOR=\n")

    for i, w in enumerate(words):
        # Vivado COE 要小写/大写都行，这里用 8 位 16 进制，不加 0x
        line = f"{w:08x}"
        if i == len(words) - 1:
            f.write(line + ";\n")  # 最后一行以 ';' 结尾
        else:
            f.write(line + ",\n")

print("test_prog.coe generated.")