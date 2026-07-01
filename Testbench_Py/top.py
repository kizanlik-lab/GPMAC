import numpy as np

# --- CONFIGURATION PARAMETERS ---
IMG_WIDTH = 16
IMG_HEIGHT = 16
FILTER_SIZE = 5
STRIDE = 1
BAUD_RATE = 115200

# --- DYNAMIC ADDRESSES ---
IMAGE_BASE_ADDR = 0x00000000
WEIGHT_BASE_ADDR = IMG_WIDTH * IMG_HEIGHT
RESULT_BASE_ADDR = WEIGHT_BASE_ADDR + 100

# --- BRIDGE PACKAGING FUNCTIONS (LITTLE-ENDIAN) ---
def pack_cfg_write(addr, data):
    return [0x02, addr & 0xFF, (data & 0xFF), ((data >> 8) & 0xFF), ((data >> 16) & 0xFF), ((data >> 24) & 0xFF)]

def pack_ram_write(addr, data_bytes):
    length = len(data_bytes)
    pkt = [0x01, (addr & 0xFF), ((addr >> 8) & 0xFF), ((addr >> 16) & 0xFF)]
    pkt += [(length & 0xFF), ((length >> 8) & 0xFF), ((length >> 16) & 0xFF), ((length >> 24) & 0xFF)]
    pkt += data_bytes
    return pkt

def pack_ram_read(addr, length):
    pkt = [0x03, (addr & 0xFF), ((addr >> 8) & 0xFF), ((addr >> 16) & 0xFF)]
    pkt += [(length & 0xFF), ((length >> 8) & 0xFF), ((length >> 16) & 0xFF), ((length >> 24) & 0xFF)]
    return pkt

# --- 1. DATA GENERATION ---
np.random.seed(42)
image = np.random.randint(0, 10, (IMG_HEIGHT, IMG_WIDTH), dtype=np.int32)
weights = np.random.randint(-5, 6, (FILTER_SIZE, FILTER_SIZE), dtype=np.int32)

# --- HARDWARE WEIGHT PADDING ---
tiles = 4
grid_size = 2
pad_dim = 6
w_padded = np.zeros((pad_dim, pad_dim), dtype=np.int32)
w_padded[0:FILTER_SIZE, 0:FILTER_SIZE] = weights

weights_hw = []
for tile in range(tiles):
    ty = tile // grid_size
    tx = tile % grid_size
    for py in range(3):
        for px in range(3):
            weights_hw.append(w_padded[ty * 3 + py, tx * 3 + px] & 0xFF)

# --- 2. CALCULATE EXPECTED RESULTS (MAC) ---
expected_results = []
tile_step = 32 - FILTER_SIZE + STRIDE
main_memory = np.zeros(0x100000, dtype=np.int32)
main_memory[IMAGE_BASE_ADDR:WEIGHT_BASE_ADDR] = image.flatten()
main_memory[WEIGHT_BASE_ADDR:WEIGHT_BASE_ADDR+len(weights_hw)] = weights_hw

for block_y in range(0, IMG_HEIGHT - FILTER_SIZE + 1, tile_step):
    for block_x in range(0, IMG_WIDTH - FILTER_SIZE + 1, tile_step):
        bram = np.zeros((32, 32), dtype=np.int32)
        valid_px = min(32, IMG_WIDTH - block_x)
        valid_py = min(32, IMG_HEIGHT - block_y)

        for by in range(32):
            for bx in range(32):
                if bx < valid_px and by < valid_py:
                    mem_addr = (block_y + by) * IMG_WIDTH + (block_x + bx)
                    bram[by, bx] = main_memory[mem_addr]

        for loc_y in range(0, 32 - FILTER_SIZE + 1, STRIDE):
            for loc_x in range(0, 32 - FILTER_SIZE + 1, STRIDE):
                if (block_x + loc_x + FILTER_SIZE) > IMG_WIDTH or (block_y + loc_y + FILTER_SIZE) > IMG_HEIGHT:
                    continue
                mac_result = 0
                for py in range(FILTER_SIZE):
                    for px in range(FILTER_SIZE):
                        pixel = bram[loc_y + py, loc_x + px]
                        wt = weights[py, px]
                        mac_result += pixel * wt
                expected_results.append(mac_result & 0xFF)

# --- 3. CREATE UART STIMULUS PACKETS ---
uart_tx_bytes = []

# Write Configurations
uart_tx_bytes += pack_cfg_write(5, IMG_WIDTH)
uart_tx_bytes += pack_cfg_write(6, IMG_HEIGHT)
uart_tx_bytes += pack_cfg_write(7, IMAGE_BASE_ADDR)
uart_tx_bytes += pack_cfg_write(9, WEIGHT_BASE_ADDR)
uart_tx_bytes += pack_cfg_write(8, RESULT_BASE_ADDR)
uart_tx_bytes += pack_cfg_write(2, 0x0015)
uart_tx_bytes += pack_cfg_write(3, 0)
uart_tx_bytes += pack_cfg_write(4, 0)

# Write RAM Data
uart_tx_bytes += pack_ram_write(IMAGE_BASE_ADDR, image.flatten().tolist())
uart_tx_bytes += pack_ram_write(WEIGHT_BASE_ADDR, weights_hw)

# Start System (start_sys = 1)
uart_tx_bytes += pack_cfg_write(0, 0x00000001)

# Send Read Results Command from RAM
uart_tx_bytes += pack_ram_read(RESULT_BASE_ADDR, len(expected_results))

# Save to Files
with open("uart_stimulus.hex", "w") as f:
    for b in uart_tx_bytes:
        f.write(f"{b:02X}\n")

with open("uart_expected.hex", "w") as f:
    for b in expected_results:
        f.write(f"{b:02X}\n")

print(f"Packets successfully generated for top module test!")
print(f"Stimulus Payload Size (Bytes): {len(uart_tx_bytes)}")
print(f"Expected Results Size (Bytes): {len(expected_results)}")