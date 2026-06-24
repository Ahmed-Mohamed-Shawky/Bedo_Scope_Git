import numpy as np
import matplotlib.pyplot as plt

# Load 1 MB of the saved binary data
# The C++ app saved raw bytes.
filename = "output.bin"
try:
    with open(filename, "rb") as f:
        # Skip the first few megabytes just to get to stable data
        f.seek(10 * 1024 * 1024)
        raw_data = f.read(1024 * 1024) # Read 1MB
except FileNotFoundError:
    print(f"Error: {filename} not found. Did you run the C++ dumper first?")
    exit(1)

# Convert to numpy array of bytes
data_array = np.frombuffer(raw_data, dtype=np.uint8)

# Assuming the FX3 sends 16-bit words (ADC A on Lower byte, ADC B on Upper byte)
adc_a = data_array[0::2]
adc_b = data_array[1::2]

# Plot a small window of 8000 samples (which covers several 512-sample boundaries)
# If the C++ app works, there will be NO phase jumps in the sine wave!
window_size = 8000
plt.figure(figsize=(15, 5))
plt.plot(adc_a[:window_size], label='ADC A (Lower Byte)', color='blue')
# plt.plot(adc_b[:window_size], label='ADC B (Upper Byte)', color='red')

plt.title("Continuous Data Verification (No Dropped Samples!)")
plt.xlabel("Sample Index")
plt.ylabel("ADC Value")
plt.legend()
plt.grid(True)
plt.show()
