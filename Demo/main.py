import serial
import time
import numpy as np
import cv2

PORT = 'COM5'
BAUD_RATE = 115200

IMG_PATH = 'Cameraman.tif'
FILTER_SIZE = 3
STRIDE = 1
OPCODE = 0
SHIFT_AMOUNT = 10
SATURE_EN = 1
RELU_EN = 0
BIAS = 0

IMAGE_BASE_ADDR = 0x00000000


def pack_cfg_write(addr, data):
    return bytearray(
        [0x02, addr & 0xFF, (data & 0xFF), ((data >> 8) & 0xFF), ((data >> 16) & 0xFF), ((data >> 24) & 0xFF)])


def pack_cfg_read(addr):
    return bytearray([0x04, addr & 0xFF])


def pack_ram_write(addr, data_bytes):
    length = len(data_bytes)
    pkt = bytearray([0x01, (addr & 0xFF), ((addr >> 8) & 0xFF), ((addr >> 16) & 0xFF)])
    pkt += bytearray([(length & 0xFF), ((length >> 8) & 0xFF), ((length >> 16) & 0xFF), ((length >> 24) & 0xFF)])
    pkt += bytearray(data_bytes)
    return pkt


def pack_ram_read(addr, length):
    pkt = bytearray([0x03, (addr & 0xFF), ((addr >> 8) & 0xFF), ((addr >> 16) & 0xFF)])
    pkt += bytearray([(length & 0xFF), ((length >> 8) & 0xFF), ((length >> 16) & 0xFF), ((length >> 24) & 0xFF)])
    return pkt


def get_padded_weights(weights, f_size):
    if f_size <= 3:
        tiles = 1
        grid_size = 1
        pad_dim = 3
    elif f_size <= 6:
        tiles = 4
        grid_size = 2
        pad_dim = 6
    elif f_size <= 9:
        tiles = 9
        grid_size = 3
        pad_dim = 9
    elif f_size <= 11:
        tiles = 16
        grid_size = 4
        pad_dim = 12
    else:
        raise ValueError()

    w_padded = np.zeros((pad_dim, pad_dim), dtype=np.int32)
    w_padded[0:f_size, 0:f_size] = weights

    weights_hw = []
    for tile in range(tiles):
        ty = tile // grid_size
        tx = tile % grid_size
        for py in range(3):
            for px in range(3):
                weights_hw.append(int(w_padded[ty * 3 + py, tx * 3 + px]) & 0xFF)
    return weights_hw


print("1. Preparing image and filter data...")
img = cv2.imread(IMG_PATH, cv2.IMREAD_GRAYSCALE)
img_height, img_width = img.shape
image_data = img.flatten().tolist()

WEIGHT_BASE_ADDR = img_width * img_height
RESULT_BASE_ADDR = WEIGHT_BASE_ADDR + 1024

# Filter
weights = np.array([
    [114, 114, 114],
    [114, 114, 114],
    [114, 114, 114],

], dtype=np.int32)

weights_hw = get_padded_weights(weights, FILTER_SIZE)

reg2_val = (OPCODE << 6) | (STRIDE << 4) | FILTER_SIZE
reg3_val = (RELU_EN << 5) | (SATURE_EN << 4) | SHIFT_AMOUNT

print(f"2. Connecting to {PORT} at {BAUD_RATE} baud...")
ser = serial.Serial(PORT, BAUD_RATE, timeout=10)

print("3. Writing configuration data to FPGA...")
ser.write(pack_cfg_write(5, img_width))
ser.write(pack_cfg_write(6, img_height))
ser.write(pack_cfg_write(7, IMAGE_BASE_ADDR))
ser.write(pack_cfg_write(8, RESULT_BASE_ADDR))
ser.write(pack_cfg_write(9, WEIGHT_BASE_ADDR))
ser.write(pack_cfg_write(2, reg2_val))
ser.write(pack_cfg_write(3, reg3_val))
ser.write(pack_cfg_write(4, BIAS))

print("4. Sending Image Data to RAM...")
ser.write(pack_ram_write(IMAGE_BASE_ADDR, image_data))

print("5. Sending Filter Weights to RAM...")
ser.write(pack_ram_write(WEIGHT_BASE_ADDR, weights_hw))

print("6. Sending START command (start_sys = 1)...")
ser.write(pack_cfg_write(0, 1))

print("7. FPGA is processing, waiting for sys_done flag...")
wait_cnt = 0

while True:
    ser.reset_input_buffer()
    ser.write(pack_cfg_read(1))
    status_bytes = ser.read(4)
    wait_cnt += 1

    print(f"   [Raw Data] Demo {wait_cnt}: {status_bytes}")

    if len(status_bytes) == 4:
        status_val = int.from_bytes(status_bytes, byteorder='little')

        sys_done = (status_val >> 0) & 1  # Bit 0
        sys_busy = (status_val >> 4) & 1  # Bit 4

        print(f"   [Reg 1 Value]: {bin(status_val)} (Busy: {sys_busy}, Done: {sys_done})")

        if sys_done:
            print("   -> sys_done flag received! Processing complete.")
            break
    else:
        print(f"   -> Warning: Waited 4 byte, Comed {len(status_bytes)} byte!")

    time.sleep(0.1)

print("8. Fetching processed results from FPGA...")
tile_step = 32 - FILTER_SIZE + STRIDE
out_width = ((img_width - FILTER_SIZE) // STRIDE) + 1
out_height = ((img_height - FILTER_SIZE) // STRIDE) + 1
total_results = out_width * out_height

ser.write(pack_ram_read(RESULT_BASE_ADDR, total_results))
result_data = ser.read(total_results)

print(f"   -> Expected: {total_results} bytes, Received: {len(result_data)} bytes")

if len(result_data) != total_results:
    print("   -> ERROR: Not enough data received! Check UART RX line.")
else:
    print("9. Reconstructing image matrix and saving...")
    out_img = np.zeros((out_height, out_width), dtype=np.uint8)
    idx = 0
    for block_y in range(0, img_height - FILTER_SIZE + 1, tile_step):
        for block_x in range(0, img_width - FILTER_SIZE + 1, tile_step):
            for loc_y in range(0, 32 - FILTER_SIZE + 1, STRIDE):
                for loc_x in range(0, 32 - FILTER_SIZE + 1, STRIDE):
                    if (block_x + loc_x + FILTER_SIZE) > img_width or (block_y + loc_y + FILTER_SIZE) > img_height:
                        continue
                    out_img[(block_y + loc_y) // STRIDE, (block_x + loc_x) // STRIDE] = result_data[idx]
                    idx += 1

    cv2.imwrite('output.png', out_img)
    print("10. SUCCESS: 'output.png' has been created!")

ser.close()
print("Connection closed.")