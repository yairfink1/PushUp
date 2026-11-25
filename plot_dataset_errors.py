#!/usr/bin/env python3
"""
plot_dataset_errors.py

Generates a comprehensive 4-quadrant diagnostic dashboard for the PushUp dataset,
split by TRAIN vs TEST2 (using split.json):
1. Subplot 1: Distribution of True Reps (Histogram / Bar chart) split by TRAIN vs TEST2
2. Subplot 2: True Reps vs. Detected Reps (Scatter plot with y = x parity reference line & split markers)
3. Subplot 3: Residual / Error Plot (True - Detected vs. Duration and Rep Count)
4. Subplot 4: Summary table of dataset performance and any residual outliers
Saves high-resolution figure to dataset_analysis.png.
"""

import os
import sys
import glob
import json
from typing import List, Dict, Any, Set
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D

from detect_pushups import (
    extract_high_freq_accel,
    extract_true_reps,
    simulate_pushup_detector,
)


def load_test_set_names(workspace_dir: str) -> Set[str]:
    """Loads held-out test set filenames from split.json if available."""
    split_path = os.path.join(workspace_dir, "split.json")
    if os.path.isfile(split_path):
        with open(split_path, "r", encoding="utf-8") as f:
            data = json.load(f)
            return set(data.get("test2", data.get("test", [])))
    return set()


def load_dataset(data_dir: str) -> List[Dict[str, Any]]:
    """
    Discovers and extracts raw accelerometer signals and true reps
    for all .fit workout sets in data_dir.
    """
    fit_paths = sorted(glob.glob(os.path.join(data_dir, "*.fit")))
    dataset = []

    for path in fit_paths:
        fname = os.path.basename(path)
        df = extract_high_freq_accel(path)
        if df is None or len(df) == 0:
            continue

        true_reps = extract_true_reps(path)
        if true_reps is None:
            continue

        dataset.append({
            "path": path,
            "filename": fname,
            "df": df,
            "true_reps": true_reps,
            "duration_s": len(df) / 100.0,
            "n_samples": len(df),
        })

    return dataset


def evaluate_dataset(dataset: List[Dict[str, Any]], test_names: Set[str]) -> Dict[str, Any]:
    """
    Runs the PushUp detector across all dataset files and aggregates accuracy metrics
    overall and split by TRAIN vs TEST2.
    """
    results = []
    exact_matches = 0
    overcount_sets = 0
    undercount_sets = 0
    within_1_count = 0
    abs_errors = []

    train_total = 0
    train_exact = 0
    train_within_1 = 0
    train_abs_errors = []

    test_total = 0
    test_exact = 0
    test_within_1 = 0
    test_abs_errors = []

    for item in dataset:
        fname = item["filename"]
        is_test = fname in test_names
        trace = simulate_pushup_detector(item["df"])
        confirmed = trace[0]
        det_reps = len(confirmed)
        true_reps = item["true_reps"]
        error = det_reps - true_reps
        abs_err = abs(error)

        if abs_err <= 1:
            within_1_count += 1

        if error == 0:
            exact_matches += 1
        elif error > 0:
            overcount_sets += 1
        else:
            undercount_sets += 1

        if is_test:
            test_total += 1
            test_abs_errors.append(abs_err)
            if error == 0:
                test_exact += 1
            if abs_err <= 1:
                test_within_1 += 1
        else:
            train_total += 1
            train_abs_errors.append(abs_err)
            if error == 0:
                train_exact += 1
            if abs_err <= 1:
                train_within_1 += 1

        abs_errors.append(abs_err)
        results.append({
            "filename": fname,
            "is_test": is_test,
            "true_reps": true_reps,
            "detected_reps": det_reps,
            "error": error,
            "abs_error": abs_err,
            "duration_s": item["duration_s"],
        })

    return {
        "file_results": results,
        "exact_matches": exact_matches,
        "within_1_count": within_1_count,
        "overcount_sets": overcount_sets,
        "undercount_sets": undercount_sets,
        "mae": float(np.mean(abs_errors)) if abs_errors else 0.0,
        "total_sets": len(dataset),
        "train_total": train_total,
        "train_exact": train_exact,
        "train_within_1": train_within_1,
        "train_mae": float(np.mean(train_abs_errors)) if train_abs_errors else 0.0,
        "test_total": test_total,
        "test_exact": test_exact,
        "test_within_1": test_within_1,
        "test_mae": float(np.mean(test_abs_errors)) if test_abs_errors else 0.0,
    }


def generate_dashboard(output_path: str = "dataset_analysis.png"):
    workspace_dir = os.path.dirname(os.path.abspath(__file__))
    data_dir = os.path.join(workspace_dir, "data")

    print(f"Loading PushUp dataset from: {data_dir}")
    dataset = load_dataset(data_dir)
    test_names = load_test_set_names(workspace_dir)
    n_test = sum(1 for d in dataset if d["filename"] in test_names)
    print(f"Loaded {len(dataset)} valid workout sets ({len(dataset) - n_test} TRAIN, {n_test} TEST2).")

    # Evaluate using default detector parameters
    metrics = evaluate_dataset(dataset, test_names)

    results = metrics["file_results"]
    true_reps = np.array([r["true_reps"] for r in results])
    det_reps = np.array([r["detected_reps"] for r in results])
    errors = det_reps - true_reps  # Positive: overcount, Negative: undercount
    residuals = true_reps - det_reps  # Positive: undercounted reps
    durations = np.array([r["duration_s"] for r in results])
    is_test_mask = np.array([r["is_test"] for r in results])

    fig = plt.figure(figsize=(16, 12), dpi=150)
    plt.suptitle(
        f"Garmin Push-Up Dataset Analysis & Repetition Detector Diagnostics\n"
        f"Total: {metrics['total_sets']} Sets | Exact: {metrics['exact_matches']}/{metrics['total_sets']} ({metrics['exact_matches']/metrics['total_sets']*100:.1f}%) | "
        f"±1 Rep: {metrics['within_1_count']}/{metrics['total_sets']} ({metrics['within_1_count']/metrics['total_sets']*100:.1f}%) | MAE: {metrics['mae']:.3f} reps/set",
        fontsize=14, fontweight="bold", y=0.98
    )

    # ------------------------------------------------------------------------
    # Subplot 1: Distribution of True Reps (Stacked TRAIN vs TEST2)
    # ------------------------------------------------------------------------
    ax1 = fig.add_subplot(2, 2, 1)
    max_rep = int(np.max(true_reps)) if len(true_reps) > 0 else 25
    all_reps = np.arange(1, max_rep + 2)
    train_counts = [np.sum((true_reps == r) & (~is_test_mask)) for r in all_reps]
    test_counts = [np.sum((true_reps == r) & is_test_mask) for r in all_reps]

    ax1.bar(all_reps, train_counts, width=0.75, color="#5b2c8f", edgecolor="black", alpha=0.85, label=f"TRAIN ({metrics['train_total']})")
    ax1.bar(all_reps, test_counts, bottom=train_counts, width=0.75, color="#e67e22", edgecolor="black", alpha=0.85, label=f"TEST2 ({metrics['test_total']})")

    ax1.set_title(f"1. Distribution of True Reps ({len(results)} Push-Up Sets)", fontsize=12, fontweight="bold")
    ax1.set_xlabel("True Rep Count", fontsize=10)
    ax1.set_ylabel("Number of Workout Sets", fontsize=10)
    ax1.grid(True, linestyle=":", alpha=0.6, axis="y")
    ax1.set_xticks(np.arange(0, max_rep + 2, 2 if max_rep > 10 else 1))
    ax1.legend(loc="upper right", fontsize=9)
    for i, r in enumerate(all_reps):
        tot = train_counts[i] + test_counts[i]
        if tot > 0:
            ax1.text(r, tot + 0.08, str(int(tot)), ha="center", va="bottom", fontsize=9, fontweight="bold")

    # ------------------------------------------------------------------------
    # Subplot 2: True Reps vs. Detected Reps (Parity Plot)
    # ------------------------------------------------------------------------
    ax2 = fig.add_subplot(2, 2, 2)
    max_val = max(np.max(true_reps), np.max(det_reps)) + 2 if len(true_reps) > 0 else 30
    ax2.plot([0, max_val], [0, max_val], "k--", lw=1.5, label="Ideal Parity (y = x)")

    # Color code points: green = exact match, red = undercount, blue = overcount
    colors = []
    for e in errors:
        if e == 0:
            colors.append("#28a745")  # Green
        elif e < 0:
            colors.append("#dc3545")  # Red (undercount)
        else:
            colors.append("#007bff")  # Blue (overcount)

    train_idx = np.where(~is_test_mask)[0]
    test_idx = np.where(is_test_mask)[0]

    if len(train_idx) > 0:
        ax2.scatter(
            true_reps[train_idx], det_reps[train_idx],
            c=[colors[i] for i in train_idx],
            s=75, marker="o", edgecolors="black", linewidth=0.8, zorder=5, label="TRAIN Set"
        )
    if len(test_idx) > 0:
        ax2.scatter(
            true_reps[test_idx], det_reps[test_idx],
            c=[colors[i] for i in test_idx],
            s=130, marker="*", edgecolors="black", linewidth=0.9, zorder=6, label="TEST2 Set"
        )

    ax2.set_title(f"2. True Reps vs. Detected Reps (MAE = {metrics['mae']:.3f})", fontsize=12, fontweight="bold")
    ax2.set_xlabel("True Reps (Recorded in FIT Session)", fontsize=10)
    ax2.set_ylabel("Detected Reps (PushUpDetector Engine)", fontsize=10)
    ax2.set_xlim(0, max_val)
    ax2.set_ylim(0, max_val)
    ax2.grid(True, linestyle=":", alpha=0.6)

    # Custom legend
    legend_elements = [
        Line2D([0], [0], color="k", linestyle="--", label="Ideal Parity (y = x)"),
        Line2D([0], [0], marker="o", color="w", markerfacecolor="#28a745", markersize=8, markeredgecolor="k", label=f"Exact Match ({metrics['exact_matches']})"),
        Line2D([0], [0], marker="o", color="w", markerfacecolor="#dc3545", markersize=8, markeredgecolor="k", label=f"Undercount ({metrics['undercount_sets']})"),
        Line2D([0], [0], marker="o", color="w", markerfacecolor="#007bff", markersize=8, markeredgecolor="k", label=f"Overcount ({metrics['overcount_sets']})"),
        Line2D([0], [0], marker="*", color="w", markerfacecolor="#e67e22", markersize=10, markeredgecolor="k", label=f"TEST2 Set ({metrics['test_total']})"),
    ]
    ax2.legend(handles=legend_elements, loc="upper left", fontsize=8.5)

    # ------------------------------------------------------------------------
    # Subplot 3: Residual / Error Plot (True - Detected vs Duration)
    # ------------------------------------------------------------------------
    ax3 = fig.add_subplot(2, 2, 3)
    ax3.axhline(0, color="black", linestyle="-", lw=1.2)
    ax3.axhspan(-1, 1, color="green", alpha=0.12, label="Acceptable Band (±1 Rep)")

    sc = ax3.scatter(durations, residuals, c=true_reps, cmap="viridis", s=80, edgecolors="black", linewidth=0.8, zorder=5)
    cbar = plt.colorbar(sc, ax=ax3)
    cbar.set_label("True Rep Count", fontsize=9)

    ax3.set_title("3. Detection Residuals (True - Detected) vs. Workout Duration", fontsize=12, fontweight="bold")
    ax3.set_xlabel("Workout Duration (seconds)", fontsize=10)
    ax3.set_ylabel("Residual: True - Detected Reps", fontsize=10)
    ax3.set_ylim(-3, 3)
    ax3.grid(True, linestyle=":", alpha=0.6)
    ax3.legend(loc="upper left", fontsize=9)

    # Annotate points with filenames/reps
    for i, r in enumerate(results):
        label_text = f"{r['true_reps']}r"
        if r["is_test"]:
            label_text += " [T2]"
        if residuals[i] != 0:
            label_text += f" ({residuals[i]:+d})"
        ax3.annotate(
            label_text,
            (durations[i], residuals[i]),
            xytext=(0, 9 if residuals[i] >= 0 else -14),
            textcoords="offset points",
            fontsize=8,
            ha="center",
            fontweight="bold",
            color="#155724" if residuals[i] == 0 else ("#b30000" if residuals[i] > 0 else "#004085")
        )

    # ------------------------------------------------------------------------
    # Subplot 4: Summary Table
    # ------------------------------------------------------------------------
    ax4 = fig.add_subplot(2, 2, 4)
    ax4.axis("off")
    ax4.set_title("4. Dataset Summary & Performance Breakdown", fontsize=12, fontweight="bold")

    # Sort so TEST2 sets and any errors appear at top, capped at 16 rows for readability
    sorted_rows = sorted(results, key=lambda x: (x["abs_error"], x["is_test"], x["filename"]), reverse=True)[:16]

    table_data = []
    for r in sorted_rows:
        sign = "+" if r["error"] > 0 else ""
        split_lbl = "TEST2" if r["is_test"] else "TRAIN"
        short_name = r["filename"]
        if len(short_name) > 34:
            short_name = short_name[:19] + "..." + short_name[-12:]
        table_data.append([
            split_lbl,
            short_name,
            str(r["true_reps"]),
            str(r["detected_reps"]),
            f"{sign}{r['error']}" if r["error"] != 0 else "0",
            f"{r['duration_s']:.1f}s"
        ])

    table = ax4.table(
        cellText=table_data,
        colLabels=["Split", "Filename", "True", "Det", "Error", "Duration"],
        colWidths=[0.13, 0.41, 0.10, 0.10, 0.12, 0.14],
        loc="center",
        cellLoc="center"
    )
    table.auto_set_font_size(False)
    table.set_fontsize(8.5)
    table.scale(1.0, 1.35)

    # Style header row
    for col_idx in range(6):
        cell = table[(0, col_idx)]
        cell.set_facecolor("#5b2c8f")
        cell.set_text_props(color="white", weight="bold")

    # Style data rows based on split and exact match vs mismatch
    for row_idx, r in enumerate(sorted_rows, 1):
        if r["error"] != 0:
            color = "#ffebee" if r["error"] < 0 else "#e3f2fd"
        elif r["is_test"]:
            color = "#fff8e1"
        else:
            color = "#e8f5e9"
        for col_idx in range(6):
            table[(row_idx, col_idx)].set_facecolor(color)

    plt.tight_layout(rect=[0, 0.02, 1, 0.95])
    fig_path = os.path.join(workspace_dir, output_path)
    plt.savefig(fig_path, dpi=150)
    plt.close()
    print(f"Diagnostic dashboard saved successfully to: {fig_path}\n")

    # Print summary metrics to console
    print("=" * 72)
    print(" PUSHUP DATASET EVALUATION SUMMARY (TRAIN vs TEST2)")
    print("=" * 72)
    print(f" Total Workout Sets   : {metrics['total_sets']} ({metrics['train_total']} TRAIN, {metrics['test_total']} TEST2)")
    if metrics["train_total"] > 0:
        print(f" TRAIN Exact Matches  : {metrics['train_exact']}/{metrics['train_total']} ({metrics['train_exact']/metrics['train_total']*100:.1f}%) | +/-1 Rep: {metrics['train_within_1']}/{metrics['train_total']} ({metrics['train_within_1']/metrics['train_total']*100:.1f}%) | MAE: {metrics['train_mae']:.3f}")
    if metrics["test_total"] > 0:
        print(f" TEST2 Exact Matches  : {metrics['test_exact']}/{metrics['test_total']} ({metrics['test_exact']/metrics['test_total']*100:.1f}%) | +/-1 Rep: {metrics['test_within_1']}/{metrics['test_total']} ({metrics['test_within_1']/metrics['test_total']*100:.1f}%) | MAE: {metrics['test_mae']:.3f}")
    print(f" Overall Exact Match  : {metrics['exact_matches']}/{metrics['total_sets']} ({metrics['exact_matches']/metrics['total_sets']*100:.1f}%) | MAE: {metrics['mae']:.3f} reps")
    print("=" * 72)


if __name__ == "__main__":
    out_file = sys.argv[1] if len(sys.argv) > 1 else "dataset_analysis.png"
    generate_dashboard(out_file)
