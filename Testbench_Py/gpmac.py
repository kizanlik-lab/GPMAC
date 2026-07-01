import numpy as np

# --- CONFIGURATION PARAMETERS ---
IMG_WIDTH = 240
IMG_HEIGHT = 240
FILTER_SIZE = 5
STRIDE = 1

def get_hw_padding_params(filter_size):
    """
    Determines the number of tiles and the padded dimension based on
    the hardware's main_controller logic. Each hardware tile processes a 3x3 grid.
    """
    if filter_size <= 3:
        return 1, 3   # 1 tile (1x1), padded to 3x3
    elif filter_size <= 6:
        return 4, 6   # 4 tiles (2x2), padded to 6x6
    elif filter_size <= 9:
        return 9, 9   # 9 tiles (3x3), padded to 9x9
    elif filter_size <= 12:
        return 16, 12 # 16 tiles (4x4), padded to 12x12
    else:
        raise ValueError("Filter size unsupported by current hardware logic (max 12).")

# --- INITIALIZATION & SEED ---
np.random.seed(42)

tiles, pad_dim = get_hw_padding_params(FILTER_SIZE)
grid_size = pad_dim // 3

# --- DYNAMIC ADDRESS CALCULATION ---
IMAGE_BASE_ADDR = 0x00000000
WEIGHT_BASE_ADDR = IMG_WIDTH * IMG_HEIGHT
RESULT_BASE_ADDR = WEIGHT_BASE_ADDR + (tiles * 9)

print(f"--- Configuration ---")
print(f"Image: {IMG_WIDTH}x{IMG_HEIGHT}")
print(f"Filter: {FILTER_SIZE}x{FILTER_SIZE} (Padded to {pad_dim}x{pad_dim})")
print(f"Tiles: {tiles}")
print(f"Stride: {STRIDE}")

print(f"\n--- Testbench Configuration ---")
print(f"cfg_write(4'd6, 32'h{IMAGE_BASE_ADDR:08X}); // Base Addr: Image Data")
print(f"cfg_write(4'd8, 32'h{WEIGHT_BASE_ADDR:08X}); // Base Addr: Weights")
print(f"cfg_write(4'd7, 32'h{RESULT_BASE_ADDR:08X}); // Base Addr: Results")
print(f"----------------------------------------------\n")

# --- 1. GENERATE DATA ---
image = np.random.randint(0, 10, (IMG_HEIGHT, IMG_WIDTH), dtype=np.int32)
weights = np.random.randint(-5, 6, (FILTER_SIZE, FILTER_SIZE), dtype=np.int32)

with open("image_data.txt", "w") as f:
    for val in image.flatten():
        f.write(f"{val & 0xFF:02X}\n")

# --- 2. HARDWARE WEIGHT PADDING ---
w_padded = np.zeros((pad_dim, pad_dim), dtype=np.int32)
w_padded[0:FILTER_SIZE, 0:FILTER_SIZE] = weights

weights_hw = []
for tile in range(tiles):
    ty = tile // grid_size
    tx = tile % grid_size
    for py in range(3):
        for px in range(3):
            weights_hw.append(w_padded[ty * 3 + py, tx * 3 + px])

with open("weights.txt", "w") as f:
    for val in weights_hw:
        f.write(f"{val & 0xFF:02X}\n")

# --- 3. CALCULATE EXPECTED RESULTS ---
tile_step = 32 - FILTER_SIZE + STRIDE

flat_image = image.flatten()

main_memory_size = WEIGHT_BASE_ADDR + len(weights_hw)
main_memory = np.zeros(main_memory_size, dtype=np.int32)

main_memory[IMAGE_BASE_ADDR:WEIGHT_BASE_ADDR] = flat_image
main_memory[WEIGHT_BASE_ADDR:RESULT_BASE_ADDR] = weights_hw

total_results = 0
current_addr = RESULT_BASE_ADDR

with open("expected_results.txt", "w") as f:
    for block_y in range(0, IMG_HEIGHT - FILTER_SIZE + 1, tile_step):
        for block_x in range(0, IMG_WIDTH - FILTER_SIZE + 1, tile_step):

            bram = np.zeros((32, 32), dtype=np.int32)
            valid_px = min(32, IMG_WIDTH - block_x)
            valid_py = min(32, IMG_HEIGHT - block_y)

            for by in range(32):
                for bx in range(32):
                    if bx >= valid_px or by >= valid_py:
                        bram[by, bx] = 0
                    else:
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
                            mac_result += pixel * weights[py, px]

                    f.write(f"{mac_result & 0xFF:02X}\n")
                    current_addr += 1
                    total_results += 1

print(f"--- Success ---")
print(f"Total Expected Results (MAC Operations): {total_results}")
print(f"End of Used Memory Address: 0x{current_addr:08X}")