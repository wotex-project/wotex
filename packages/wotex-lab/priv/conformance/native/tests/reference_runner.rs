use std::{
    fs,
    path::{Path, PathBuf},
    process::{Command, Output},
    sync::atomic::{AtomicUsize, Ordering},
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};

static NEXT: AtomicUsize = AtomicUsize::new(0);

fn private_directory() -> PathBuf {
    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let path = std::env::temp_dir().join(format!(
        "wotex-reference-runner-test-{}-{nonce}-{}",
        std::process::id(),
        NEXT.fetch_add(1, Ordering::Relaxed)
    ));
    fs::create_dir(&path).unwrap();
    path
}

fn run(root: &Path, wall_ms: u64, output_bytes: u64, command: &[&str]) -> Output {
    run_profile(root, wall_ms, output_bytes, &[], command)
}

fn run_profile(
    root: &Path,
    wall_ms: u64,
    output_bytes: u64,
    options: &[&str],
    command: &[&str],
) -> Output {
    Command::new(env!("CARGO_BIN_EXE_wotex-reference-runner"))
        .args([
            "--wall-ms",
            &wall_ms.to_string(),
            "--output-bytes",
            &output_bytes.to_string(),
            "--work-dir",
            root.to_str().unwrap(),
            "--temp-dir",
            root.to_str().unwrap(),
        ])
        .args(options)
        .arg("--")
        .args(command)
        .output()
        .unwrap()
}

#[test]
fn receipt_binds_success_and_exact_output() {
    let root = private_directory();
    let result = run(&root, 1_000, 1_024, &["/bin/sh", "-c", "printf ok"]);

    assert!(result.status.success());
    assert_eq!(
        String::from_utf8(result.stdout).unwrap(),
        "WOTEX_REFERENCE_RUNNER cleanup=ok outcome=exit status=0 output_bytes=2\nok"
    );
    assert!(result.stderr.is_empty());
    fs::remove_dir_all(root).unwrap();
}

// The killed descendant is no child of the runner, so the system reaps it a moment later.
fn assert_stopped(pid: i32) {
    let deadline = Instant::now() + Duration::from_secs(1);

    loop {
        if unsafe { libc::kill(pid, 0) } == -1 {
            assert_eq!(
                std::io::Error::last_os_error().raw_os_error(),
                Some(libc::ESRCH)
            );
            return;
        }

        assert!(
            Instant::now() < deadline,
            "owned descendant survived cleanup"
        );
        std::thread::sleep(Duration::from_millis(5));
    }
}

#[test]
fn timeout_kills_and_reaps_the_child_process_group() {
    let root = private_directory();
    let result = run(
        &root,
        100,
        1_024,
        &[
            "/bin/sh",
            "-c",
            "sleep 60 & child=$!; printf '%s' \"$child\" > child.pid; wait \"$child\"",
        ],
    );

    assert_eq!(result.status.code(), Some(124));
    assert!(String::from_utf8(result.stdout).unwrap().starts_with(
        "WOTEX_REFERENCE_RUNNER cleanup=ok outcome=timeout status=124 output_bytes=0\n"
    ));

    let pid: i32 = fs::read_to_string(root.join("child.pid"))
        .unwrap()
        .parse()
        .unwrap();
    assert_stopped(pid);
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn combined_output_has_one_bound_even_with_large_workbench_files() {
    let root = private_directory();
    for options in [&[][..], &["--workbench-files"][..]] {
        let marker = if options.is_empty() {
            ""
        } else {
            " workbench_files=67108864"
        };
        let ok = run_profile(
            &root,
            2000,
            4,
            options,
            &["/bin/sh", "-c", "printf ab; printf cd >&2"],
        );
        assert!(ok.status.success());
        assert_eq!(String::from_utf8(ok.stdout).unwrap(), format!("WOTEX_REFERENCE_RUNNER cleanup=ok outcome=exit status=0 output_bytes=4{marker}\nabcd"));
        let over = run_profile(
            &root,
            2000,
            4,
            options,
            &["/bin/sh", "-c", "printf abc; printf de >&2; exit 0"],
        );
        assert_eq!(over.status.code(), Some(121));
        assert_eq!(String::from_utf8(over.stdout).unwrap(), format!("WOTEX_REFERENCE_RUNNER cleanup=ok outcome=output_limit status=121 output_bytes=4{marker}\nabcd"));
    }
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn workbench_selection_cannot_choose_an_arbitrary_file_limit() {
    let root = private_directory();
    let command = ["/bin/sh", "-c", "printf 12345 > probe"];
    let normal = run(&root, 2000, 4, &command);
    assert!(!normal.status.success());
    assert!(fs::metadata(root.join("probe")).unwrap().len() <= 4);
    let workbench = run_profile(&root, 2000, 4, &["--workbench-files"], &command);
    assert!(workbench.status.success());
    assert_eq!(fs::read(root.join("probe")).unwrap(), b"12345");
    let too_large = run_profile(
        &root,
        2000,
        1024,
        &["--workbench-files"],
        &[
            "/bin/sh",
            "-c",
            "dd if=/dev/zero of=probe bs=1024 seek=65536 count=1 2>/dev/null",
        ],
    );
    assert!(!too_large.status.success());
    assert!(fs::metadata(root.join("probe")).unwrap().len() <= 67108864);

    for options in [
        &["--unknown"][..],
        &["--workbench-files", "--workbench-files"][..],
        &["--workbench-files", "67108865"][..],
    ] {
        let result = run_profile(&root, 2000, 4, options, &command);
        assert_eq!(result.status.code(), Some(125));
        assert!(result.stdout.is_empty());
    }
    fs::remove_dir_all(root).unwrap();
}

#[test]
fn a_continuous_writer_cannot_avoid_output_refusal_or_cleanup() {
    let root = private_directory();
    let result = run_profile(
        &root,
        3000,
        100000,
        &["--workbench-files"],
        &["/bin/sh", "-c", "exec yes x"],
    );
    assert_eq!(result.status.code(), Some(121));
    let header = b"WOTEX_REFERENCE_RUNNER cleanup=ok outcome=output_limit status=121 output_bytes=100000 workbench_files=67108864\n";
    assert!(result.stdout.starts_with(header));
    assert_eq!(result.stdout.len(), header.len() + 100000);
    assert_eq!(fs::read_dir(&root).unwrap().count(), 0);
    fs::remove_dir_all(root).unwrap();
}
