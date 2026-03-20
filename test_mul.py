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
    tot = len(A)
    part = tot // 4
    sum0 = sum(muls[0:part])
    sum1 = sum(muls[part:2*part])
    sum2 = sum(muls[2*part:3*part])
    sum3 = sum(muls[3*part:4*part])
    print("sum0:", sum0)
    print("sum1:", sum1 + sum0)
    print("sum2:", sum2 + sum1 + sum0)
    print("sum3:", sum3 + sum2 + sum1 + sum0)
    print("final sum:", sum0 + sum1 + sum2 + sum3)