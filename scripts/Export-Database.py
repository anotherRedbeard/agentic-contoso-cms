"""Export the local sample catalog without local accounts or authentication state."""

import sqlite3
import tempfile
from contextlib import closing
from pathlib import Path


def main() -> None:
    root = Path(__file__).resolve().parents[1]
    source = root / "src" / "Contoso.Cms" / "umbraco" / "Data" / "Umbraco.sqlite.db"
    destination = root / "data" / "Umbraco.sqlite.db"
    destination.parent.mkdir(exist_ok=True)

    with tempfile.TemporaryDirectory(dir=destination.parent) as temporary:
        snapshot = Path(temporary) / "Umbraco.sqlite.db"
        with closing(sqlite3.connect(source.as_uri() + "?mode=ro", uri=True)) as live:
            with closing(sqlite3.connect(snapshot)) as exported:
                # SQLite backup includes committed WAL data without copying a live file.
                live.backup(exported)

        with closing(sqlite3.connect(snapshot)) as exported:
            if exported.execute("SELECT id FROM umbracoUser").fetchall() != [(-1,)]:
                raise RuntimeError("Export requires the sample database's single default administrator.")
            for table in ("cmsMember", "umbracoExternalMember", "umbracoWebhook"):
                if exported.execute(f'SELECT COUNT(*) FROM "{table}"').fetchone()[0]:
                    raise RuntimeError(f"Review {table} before exporting; it may contain private data.")

            for table in (
                "umbracoOpenIddictTokens",
                "umbracoOpenIddictAuthorizations",
                "umbracoOpenIddictApplications",
                "umbracoExternalLoginToken",
                "umbracoExternalLogin",
                "umbracoTwoFactorLogin",
                "umbracoUserLogin",
                "umbracoUserData",
                "umbracoUser2ClientId",
                "umbracoAudit",
                "umbracoLog",
                "umbracoServer",
                "umbracoCacheInstruction",
                "umbracoLastSynced",
                "umbracoLongRunningOperation",
                "umbracoDistributedJob",
            ):
                exported.execute(f'DELETE FROM "{table}"')
            exported.execute(
                """UPDATE umbracoUser SET
                key = 'FFFFFFFF-FFFF-4FFF-8FFF-FFFFFFFFFFFF',
                userName = 'Sample editor', userLogin = 'editor@example.test',
                userEmail = 'editor@example.test', userPassword = '',
                passwordConfig = NULL, securityStampToken = NULL,
                failedLoginAttempts = 0, lastLockoutDate = NULL,
                lastPasswordChangeDate = NULL, lastLoginDate = NULL,
                emailConfirmedDate = NULL, invitedDate = NULL, avatar = NULL"""
            )
            exported.execute(
                """DELETE FROM umbracoKeyValue WHERE key NOT IN (
                'Umbraco.Core.Upgrader.State+Umbraco.Core',
                'Umbraco.Core.Upgrader.State+Umbraco.Core.Premigrations',
                'Umbraco.Web.PublishedCache.NuCache.Serializer',
                'UmbracoAnalyticsLevel', 'UmbracoUrlAliasGeneration',
                'UmbracoUrlGeneration')"""
            )
            exported.commit()
            # Rebuild the file so deleted credentials cannot remain in free pages.
            exported.execute("PRAGMA journal_mode=DELETE")
            exported.execute("VACUUM")
            if exported.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
                raise RuntimeError("Exported database failed its integrity check.")
            if exported.execute("PRAGMA foreign_key_check").fetchall():
                raise RuntimeError("Exported database has broken foreign keys.")
            documents = exported.execute("SELECT COUNT(*) FROM umbracoDocument").fetchone()[0]

        snapshot.replace(destination)
    print(f"Exported {documents} content documents to {destination}. Local database unchanged.")


if __name__ == "__main__":
    main()
