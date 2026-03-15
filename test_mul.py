from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import argparse


@dataclass
class CasePaths:
    case_id: int
    a_path: Path
    b_path: Path
    result_in_path: Path
    expected_uvm_path: Path
    actual_hw_path: Path


def parse_matrix(path: Path) -> list[list[int]]:
    rows: list[list[int]] = []
    for raw_line in path.read_text(encoding="ascii").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        rows.append([int(token) for token in line.split()])
    return rows


def matmul_with_result(a_mat: list[list[int]], b_mat: list[list[int]], result_in: list[list[int]]) -> list[list[int]]:
    m_size = len(a_mat)
    k_size = len(a_mat[0]) if a_mat else 0
    n_size = len(b_mat[0]) if b_mat else 0
    out = [[0 for _ in range(n_size)] for _ in range(m_size)]

    for i in range(m_size):
        for j in range(n_size):
            acc = result_in[i][j]
            for kk in range(k_size):
                acc += a_mat[i][kk] * b_mat[kk][j]
            out[i][j] = acc
    return out


def write_matrix(path: Path, matrix: list[list[int]], header: str) -> None:
    with path.open("w", encoding="ascii") as handle:
        handle.write(f"{header}\n")
        for row in matrix:
            handle.write(" ".join(str(value) for value in row))
            handle.write("\n")


def compare_matrices(lhs: list[list[int]], rhs: list[list[int]]) -> tuple[bool, str]:
    if len(lhs) != len(rhs):
        return False, f"row_count mismatch: python={len(lhs)} reference={len(rhs)}"

    for row_idx, (lhs_row, rhs_row) in enumerate(zip(lhs, rhs)):
        if len(lhs_row) != len(rhs_row):
            return False, f"col_count mismatch at row {row_idx}: python={len(lhs_row)} reference={len(rhs_row)}"
        for col_idx, (lhs_val, rhs_val) in enumerate(zip(lhs_row, rhs_row)):
            if lhs_val != rhs_val:
                return False, (
                    f"value mismatch at row={row_idx} col={col_idx}: "
                    f"python={lhs_val} reference={rhs_val}"
                )

    return True, "MATCH"


def discover_cases(output_dir: Path) -> list[CasePaths]:
    cases: list[CasePaths] = []
    for a_path in sorted(output_dir.rglob("case_*_A.txt")):
        case_tag = a_path.stem[:-2]
        case_id = int(case_tag.split("_")[1])
        case_dir = a_path.parent
        cases.append(
            CasePaths(
                case_id=case_id,
                a_path=a_path,
                b_path=case_dir / f"{case_tag}_B.txt",
                result_in_path=case_dir / f"{case_tag}_result_in.txt",
                expected_uvm_path=case_dir / f"{case_tag}_expected_uvm.txt",
                actual_hw_path=case_dir / f"{case_tag}_actual_hw.txt",
            )
        )
    return cases


def run_case(case: CasePaths) -> str:
    a_mat = parse_matrix(case.a_path)
    b_mat = parse_matrix(case.b_path)
    result_in = parse_matrix(case.result_in_path)
    expected_uvm = parse_matrix(case.expected_uvm_path)
    actual_hw = parse_matrix(case.actual_hw_path)

    python_expected = matmul_with_result(a_mat, b_mat, result_in)
    case_dir = case.a_path.parent
    python_path = case_dir / f"case_{case.case_id:04d}_python_expected.txt"
    compare_path = case_dir / f"case_{case.case_id:04d}_python_compare.txt"

    write_matrix(python_path, python_expected, f"# case_id={case.case_id} generated_by=test_mul.py")

    match_uvm, detail_uvm = compare_matrices(python_expected, expected_uvm)
    match_hw, detail_hw = compare_matrices(python_expected, actual_hw)

    with compare_path.open("w", encoding="ascii") as handle:
        handle.write(f"case_id={case.case_id}\n")
        handle.write(f"python_vs_uvm={match_uvm} {detail_uvm}\n")
        handle.write(f"python_vs_hw={match_hw} {detail_hw}\n")

    return f"case_{case.case_id:04d}: python_vs_uvm={match_uvm} python_vs_hw={match_hw}"


def main() -> None:
    parser = argparse.ArgumentParser(description="Recompute dumped matrix cases and compare them with UVM and hardware results.")
    parser.add_argument("--output-dir", default="build/simple_SA/output", help="Root directory containing dumped matrices")
    args = parser.parse_args()

    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    cases = discover_cases(output_dir)
    if not cases:
        raise SystemExit(f"No dumped cases found in {output_dir}")

    summary_lines = [run_case(case) for case in cases]
    summary_path = output_dir / "python_summary.txt"
    summary_path.write_text("\n".join(summary_lines) + "\n", encoding="ascii")
    print("\n".join(summary_lines))


if __name__ == "__main__":
    main()