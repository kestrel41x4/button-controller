PREFIX = arm-none-eabi-
TARGET = controller

ifeq ($(OS),Windows_NT)
    RM = cmd /c del /Q
else
    RM = rm -f
endif

all: $(TARGET).bin

$(TARGET).o: main.s
	$(PREFIX)as -mcpu=cortex-m4 -mthumb -g -o $@ $<

$(TARGET).elf: $(TARGET).o linker.ld
	$(PREFIX)ld -T linker.ld -o $@ $(TARGET).o

$(TARGET).bin: $(TARGET).elf
	$(PREFIX)objcopy -O binary $< $@
	$(PREFIX)size $<

clean:
	-$(RM) $(TARGET).o $(TARGET).elf $(TARGET).bin

.PHONY: all clean
