with open("row.in", "r") as f:
    A = list(f.readline().strip().split())
    B = list(f.readline().strip().split())
    sum = 0
    print("A:")
    for i in range(len(A)):
        print(hex(int(A[i])), end=" ")
    print()
    print("B:")
    for i in range(len(B)):
        print(hex(int(B[i])), end=" ")
    print()
    for i in range(len(A)):
        sum += int(A[i]) * int(B[i])
    print(sum)