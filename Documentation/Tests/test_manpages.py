"""Exercise man-page generation and installation with the real make rules."""

from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
PAGES = ('gorm.1', 'gormtool.1')


@unittest.skipUnless(shutil.which('gnustep-config'), 'GNUstep is required')
class ManPageTests(unittest.TestCase):
    def test_build_version_change_install_and_clean(self):
        with tempfile.TemporaryDirectory(prefix='gorm-man-test-') as directory:
            root = Path(directory)
            docs = root / 'Documentation'
            docs.mkdir()
            version = (ROOT / 'Version').read_text()
            (root / 'Version').write_text(version)
            for name in ('GNUmakefile', 'Makefile.postamble',
                         'gorm.1.in', 'gormtool.1.in'):
                shutil.copy(ROOT / 'Documentation' / name, docs)

            def make(target):
                result = subprocess.run(
                    ['make', '-C', str(docs), 'DOCUMENT_NAME=',
                     'DOCUMENT_TEXT_NAME=', 'DESTDIR=' + str(root / 'stage'),
                     'GNUSTEP_INSTALLATION_DOMAIN=LOCAL',
                     'GNUSTEP_LOCAL_DOC_MAN=/share/man',
                     target], capture_output=True, text=True)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

            def check_pages(expected):
                for name in PAGES:
                    text = (docs / name).read_text()
                    self.assertIn('"Gorm ' + expected + '"', text.splitlines()[0])
                    self.assertNotIn('@VERSION@', text)
                    self.assertNotIn('@DATE@', text)
                    self.assertIn('.SH DESCRIPTION', text)

            expected = '.'.join(re.search(r'^' + key + r'=(\d+)$', version,
                                         re.MULTILINE).group(1)
                                for key in ('MAJOR_VERSION', 'MINOR_VERSION',
                                            'SUBMINOR_VERSION'))
            make('all')
            check_pages(expected)
            timestamps = [(docs / name).stat().st_mtime_ns for name in PAGES]
            make('all')
            self.assertEqual(timestamps,
                             [(docs / name).stat().st_mtime_ns for name in PAGES])

            # Backdate outputs so dependency checking needs no sleep.
            for name in PAGES:
                os.utime(docs / name, (1, 1))
            (root / 'Version').write_text(version + '\nVERSION=9.8.7\n')
            make('all')
            check_pages('9.8.7')
            make('clean')
            for name in PAGES:
                self.assertFalse((docs / name).exists())
            make('install')
            check_pages('9.8.7')
            for name in PAGES:
                self.assertEqual((root / 'stage/share/man/man1' / name).read_bytes(),
                                 (docs / name).read_bytes())
            if shutil.which('man'):
                for name in PAGES:
                    result = subprocess.run(
                        ['man', '-M', str(root / 'stage/share/man'),
                         '-w', name[:-2]], capture_output=True, text=True)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(Path(result.stdout.strip()),
                                     root / 'stage/share/man/man1' / name)
            make('uninstall')
            for name in PAGES:
                self.assertFalse((root / 'stage/share/man/man1' / name).exists())


if __name__ == '__main__':
    unittest.main()
