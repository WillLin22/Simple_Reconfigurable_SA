with open("row.in", "r") as f:
    A = list(f.readline().strip().split())
    B = list(f.readline().strip().split())
    print("A:")
    for i in range(len(A)):
        print(hex(int(A[i])), end=" ")
    print()
    print("B:")
    for i in range(len(B)):
        print(hex(int(B[i])), end=" ")
    print()
    muls = [int(A[i]) * int(B[i]) for i in range(len(A))]
    tot = 0
    for i in range(0, len(A), 4):
        tot += sum(muls[i:i+4])
        print(f"sum{i//4}: {tot}")
    print(f"total: {tot}")