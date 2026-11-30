"""Exercise source packaging in disposable repos and publishing with a fake gh."""

import hashlib
import json
import os
import shutil
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / '.github/scripts'
TAG = 'gorm-1_8_0'


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / 'repo'
        self.repo.mkdir()
        self.output = self.root / 'release assets'
        self.git('init', '-q')
        self.git('config', 'user.name', 'Release Test')
        self.git('config', 'user.email', 'test@example.invalid')
        (self.repo / 'Version').write_text(
            'MAJOR_VERSION=1\nMINOR_VERSION=8\nSUBMINOR_VERSION=0\n'
            'VERSION=${MAJOR_VERSION}.${MINOR_VERSION}.${SUBMINOR_VERSION}\n')
        (self.repo / 'source.txt').write_text('committed source\n')
        self.git('add', '.')
        self.git('commit', '-qm', 'Fixture')
        self.git('tag', '-a', TAG, '-m', 'Release')

    def git(self, *args):
        return subprocess.check_output(['git', *args], cwd=self.repo)

    def package(self, tag=TAG, success=True):
        result = subprocess.run(
            ['bash', str(SCRIPTS / 'package-release.sh'), tag, str(self.output)],
            cwd=self.repo, capture_output=True, text=True)
        if success:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(self.output.exists())
        return result

    def test_archive_uses_committed_sources_and_reproducible_checksum(self):
        (self.repo / 'source.txt').write_text('uncommitted change\n')
        (self.repo / 'untracked.txt').write_text('must not ship\n')
        self.package()
        archive = self.output / 'gorm-1.8.0.tar.gz'
        original = archive.read_bytes()
        with tarfile.open(archive) as contents:
            self.assertEqual(set(contents.getnames()), {
                'gorm-1.8.0', 'gorm-1.8.0/Version', 'gorm-1.8.0/source.txt'})
            self.assertEqual(contents.extractfile('gorm-1.8.0/source.txt').read(),
                             b'committed source\n')
        checksum = archive.with_suffix('.gz.sha256').read_text()
        self.assertEqual(checksum, hashlib.sha256(original).hexdigest()
                         + '  gorm-1.8.0.tar.gz\n')
        subprocess.run(['sha256sum', '-c', archive.name + '.sha256'],
                       cwd=self.output, check=True, capture_output=True)
        self.package()
        self.assertEqual(archive.read_bytes(), original)

    def test_lightweight_tag(self):
        self.git('tag', '-d', TAG)
        self.git('tag', TAG)
        self.package()

    def test_invalid_tags(self):
        for tag in ('gorm-1.8.0', 'Gorm-1_8_0', 'gorm-1_8_0-rc1', '../bad'):
            with self.subTest(tag=tag):
                self.assertIn('Expected a release tag',
                              self.package(tag, success=False).stderr)

    def test_version_mismatch(self):
        self.assertIn('must match Version',
                      self.package('gorm-1_9_0', success=False).stderr)

    def test_missing_or_invalid_version_component(self):
        for version in ('MAJOR_VERSION=1\nMINOR_VERSION=8\n',
                        'MAJOR_VERSION=oops\nMINOR_VERSION=8\nSUBMINOR_VERSION=0\n'):
            (self.repo / 'Version').write_text(version)
            self.assertIn('Missing or invalid', self.package(success=False).stderr)

    def test_tag_must_exist(self):
        self.git('tag', '-d', TAG)
        self.package(success=False)

    def test_tag_must_match_head(self):
        self.git('commit', '--allow-empty', '-qm', 'Different commit')
        self.assertIn('checked-out commit', self.package(success=False).stderr)

    def publish(self, state):
        self.package()
        bin_dir = self.root / 'bin'
        bin_dir.mkdir()
        fake = bin_dir / 'gh'
        fake.write_text('''#!/usr/bin/env python3
import json, os, sys
with open(os.environ['GH_CALLS'], 'a') as log:
    log.write(json.dumps(sys.argv[1:]) + '\\n')
if sys.argv[2] == 'view':
    state = os.environ['RELEASE_STATE']
    if state == 'missing':
        sys.exit(1)
    print(state)
''')
        fake.chmod(0o755)
        log = self.root / 'gh-calls'
        result = subprocess.run(
            ['bash', str(SCRIPTS / 'publish-release.sh'), TAG, str(self.output)],
            env={**os.environ, 'PATH': str(bin_dir) + os.pathsep + os.environ['PATH'],
                 'GH_CALLS': str(log), 'RELEASE_STATE': state},
            capture_output=True, text=True)
        calls = [json.loads(line) for line in log.read_text().splitlines()]
        return result, calls

    def test_creates_verified_draft_with_both_assets(self):
        result, calls = self.publish('missing')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls[1], [
            'release', 'create', TAG,
            str(self.output / 'gorm-1.8.0.tar.gz'),
            str(self.output / 'gorm-1.8.0.tar.gz.sha256'),
            '--verify-tag', '--draft', '--title', 'Gorm 1.8.0', '--generate-notes'])

    def test_retry_uploads_to_existing_draft(self):
        result, calls = self.publish('true')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls[1], [
            'release', 'upload', TAG,
            str(self.output / 'gorm-1.8.0.tar.gz'),
            str(self.output / 'gorm-1.8.0.tar.gz.sha256'), '--clobber'])

    def test_published_release_is_untouched(self):
        result, calls = self.publish('false')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('already published', result.stderr)
        self.assertEqual(len(calls), 1)


class ReleaseCommandTests(unittest.TestCase):
    setUp = ReleaseTests.setUp
    git = ReleaseTests.git

    def prepare(self):
        self.git('tag', '-d', TAG)
        scripts = self.repo / 'Scripts'
        scripts.mkdir()
        shutil.copy2(ROOT / 'Scripts/release.sh', scripts / 'release.sh')
        documentation = self.repo / 'Documentation'
        documentation.mkdir()
        for name in ('readme', 'news', 'install', 'announce'):
            shutil.copy(ROOT / 'Documentation' / (name + '.texi'), documentation)
        with (self.repo / 'Version').open('a') as version_file:
            version_file.write('GNUSTEP_CORE_VERSION=0.32.0\nGNUSTEP_GCC=4.3.0\n')
        (self.repo / '.gitignore').write_text('\n'.join(
            '/Documentation/' + name for name in
            ('README', 'NEWS', 'INSTALL', 'ANNOUNCE', 'version.texi')) + '\n')
        self.git('add', '.')
        self.git('commit', '-qm', 'Release command')
        self.remote = self.root / 'remote.git'
        subprocess.run(['git', 'init', '--bare', '-q', str(self.remote)], check=True)
        self.git('remote', 'add', 'origin', str(self.remote))

    def run_release(self, *args, env=None):
        # Invoke outside the checkout to verify script-relative path handling.
        return subprocess.run(
            [str(self.repo / 'Scripts/release.sh'), *args], cwd=self.root,
            env=env, capture_output=True, text=True)

    def test_pushes_only_annotated_version_tag_and_can_retry(self):
        self.prepare()
        for attempt in range(2):
            result = self.run_release()
            self.assertEqual(result.returncode, 0, result.stderr)
        refs = subprocess.check_output(
            ['git', '--git-dir=' + str(self.remote), 'for-each-ref',
             '--format=%(refname)']).decode().splitlines()
        self.assertEqual(refs, ['refs/tags/' + TAG])
        for name in ('README', 'NEWS', 'INSTALL', 'ANNOUNCE'):
            self.assertTrue((self.repo / 'Documentation' / name).stat().st_size)
        announcement = (self.repo / 'Documentation/ANNOUNCE').read_text()
        self.assertTrue(result.stdout.endswith(announcement))
        self.assertIn('This is version 1.8.0', announcement)
        self.assertNotIn('1.5.0', announcement)
        self.assertEqual(self.git('status', '--porcelain'), b'')
        self.assertEqual(self.git('cat-file', '-t', TAG).strip(), b'tag')
        self.assertEqual(self.git('rev-parse', TAG + '^{commit}'),
                         self.git('rev-parse', 'HEAD'))

    def test_dry_run_creates_no_tag(self):
        self.prepare()
        result = self.run_release('--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Would tag commit', result.stdout)
        self.assertIn('This is version 1.8.0', result.stdout)
        self.assertFalse((self.repo / 'Documentation/ANNOUNCE').exists())
        self.assertFalse((self.repo / 'Documentation/version.texi').exists())
        self.assertEqual(self.git('tag', '--list'), b'')

    def test_dirty_tree_is_rejected(self):
        self.prepare()
        (self.repo / 'untracked').write_text('unfinished work')
        result = self.run_release()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Commit or stash', result.stderr)
        self.assertEqual(self.git('tag', '--list'), b'')

    def test_conflicting_local_tag_is_rejected(self):
        self.prepare()
        self.git('tag', TAG, 'HEAD^')
        result = self.run_release()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('refusing to move', result.stderr)
        self.assertEqual(self.git('rev-parse', TAG), self.git('rev-parse', 'HEAD^'))

    def test_conflicting_remote_tag_is_not_replaced(self):
        self.prepare()
        self.git('tag', TAG, 'HEAD^')
        self.git('push', '-q', 'origin', 'refs/tags/' + TAG)
        old = self.git('rev-parse', TAG)
        self.git('tag', '-d', TAG)
        result = self.run_release()
        self.assertNotEqual(result.returncode, 0)
        actual = subprocess.check_output(
            ['git', '--git-dir=' + str(self.remote), 'rev-parse', TAG])
        self.assertEqual(actual, old)

    def test_texinfo_failure_does_not_tag_or_replace_existing_documents(self):
        self.prepare()
        (self.repo / 'Documentation/ANNOUNCE').write_text('previous announcement')
        with (self.repo / 'Documentation/announce.texi').open('a') as source:
            source.write('\n@unknownreleasecommand\n')
        self.git('commit', '-qam', 'Invalid Texinfo')
        result = self.run_release()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('unknownreleasecommand', result.stderr)
        self.assertEqual(self.git('tag', '--list'), b'')
        self.assertEqual((self.repo / 'Documentation/ANNOUNCE').read_text(),
                         'previous announcement')
        self.assertFalse((self.repo / 'Documentation/NEWS').exists())

    def test_custom_remote(self):
        self.prepare()
        self.git('remote', 'rename', 'origin', 'release-target')
        result = self.run_release('--remote', 'release-target')
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_invalid_arguments_and_missing_remote(self):
        self.prepare()
        for args in (('--bad',), ('--remote',), ('--remote', 'missing')):
            with self.subTest(args=args):
                self.assertNotEqual(self.run_release(*args).returncode, 0)
                self.assertEqual(self.git('tag', '--list'), b'')

    def test_invalid_version_is_rejected(self):
        self.prepare()
        (self.repo / 'Version').write_text('MAJOR_VERSION=bad\n')
        self.git('commit', '-qam', 'Invalid version')
        result = self.run_release()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Missing or invalid', result.stderr)
        self.assertEqual(self.git('tag', '--list'), b'')

    def fake_publish(self, ready, *args, broken_docs=False):
        self.prepare()
        if broken_docs:
            with (self.repo / 'Documentation/announce.texi').open('a') as source:
                source.write('\n@unknownreleasecommand\n')
            self.git('commit', '-qam', 'Invalid Texinfo')
        self.git('tag', TAG)
        self.git('remote', 'set-url', 'origin', 'git@github.com:gnustep/apps-gorm.git')
        fake = self.root / 'gh'
        fake.write_text('''#!/usr/bin/env python3
import json, os, sys
with open(os.environ['GH_CALLS'], 'a') as log:
    log.write(json.dumps(sys.argv[1:]) + '\\n')
if sys.argv[2] == 'view':
    if os.environ['DRAFT_READY'] == 'missing':
        print('release not found', file=sys.stderr)
        sys.exit(1)
    print(os.environ['DRAFT_READY'])
''')
        fake.chmod(0o755)
        log = self.root / 'gh-calls'
        result = self.run_release('--publish', *args, env={
            **os.environ, 'PATH': str(self.root) + os.pathsep + os.environ['PATH'],
            'GH_CALLS': str(log), 'DRAFT_READY': ready})
        calls = ([json.loads(line) for line in log.read_text().splitlines()]
                 if log.exists() else [])
        return result, calls

    def test_texinfo_failure_prevents_github_publication(self):
        result, calls = self.fake_publish('true', broken_docs=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('unknownreleasecommand', result.stderr)
        self.assertEqual(calls, [])
        self.assertFalse((self.repo / 'Documentation/ANNOUNCE').exists())

    def test_missing_draft_explains_ci_requirement_without_publishing(self):
        result, calls = self.fake_publish('missing')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('release not found', result.stderr)
        self.assertIn('CI must finish both compiler jobs', result.stderr)
        self.assertIn('https://github.com/gnustep/apps-gorm/actions', result.stderr)
        self.assertEqual(len(calls), 1)

    def test_publish_completed_draft(self):
        result, calls = self.fake_publish('true')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls[1], ['release', 'edit', TAG, '--repo',
                                  'github.com/gnustep/apps-gorm', '--draft=false'])
        self.assertIn('gorm-1.8.0.tar.gz.sha256', calls[0][-1])
        self.assertTrue(result.stdout.endswith(
            (self.repo / 'Documentation/ANNOUNCE').read_text()))

    def test_publish_dry_run_does_not_edit(self):
        result, calls = self.fake_publish('true', '--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Would publish', result.stdout)
        self.assertIn('This is version 1.8.0', result.stdout)
        self.assertFalse((self.repo / 'Documentation/ANNOUNCE').exists())
        self.assertEqual(len(calls), 1)

    def test_incomplete_or_published_release_is_rejected(self):
        result, calls = self.fake_publish('false')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('completed source assets', result.stderr)
        self.assertEqual(len(calls), 1)


if __name__ == '__main__':
    unittest.main()
