// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include "updatemanager.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QSysInfo>

#ifndef CHIAKI_GIT_SHA
#define CHIAKI_GIT_SHA "unknown"
#endif

static const qint64 AUTO_CHECK_INTERVAL_MS = 24LL * 3600LL * 1000LL;

// Leading integer of a version component ("1-rc1" -> 1, "" -> 0).
static int versionPartToInt(const QString &s)
{
	int i = 0;
	while(i < s.size() && s[i].isDigit())
		i++;
	return i > 0 ? s.left(i).toInt() : 0;
}

// Compare two dotted version strings ("1.10.1" vs "1.9.0"). Returns -1/0/1.
static int compareVersions(const QString &a, const QString &b)
{
	const auto pa = a.split(u'.');
	const auto pb = b.split(u'.');
	const int n = qMax(pa.size(), pb.size());
	for(int i = 0; i < n; i++)
	{
		int va = i < pa.size() ? versionPartToInt(pa[i]) : 0;
		int vb = i < pb.size() ? versionPartToInt(pb[i]) : 0;
		if(va != vb)
			return va < vb ? -1 : 1;
	}
	return 0;
}

// A short commit sha depends on the repository object count: a shallow CI
// checkout abbreviates to 7 chars while the local release tag uses 8 (e.g.
// "a64bd0c" vs "a64bd0c4"). Treat them as the same commit when one is a
// prefix of the other instead of comparing the strings verbatim.
static bool sameCommitSha(const QString &a, const QString &b)
{
	static const QRegularExpression hex_re(QStringLiteral("^[0-9a-f]{7,40}$"));
	const QString sa = a.trimmed().toLower();
	const QString sb = b.trimmed().toLower();
	if(!hex_re.match(sa).hasMatch() || !hex_re.match(sb).hasMatch())
		return false;
	const int n = qMin(sa.size(), sb.size());
	return sa.left(n) == sb.left(n);
}

UpdateManager::UpdateManager(Settings *settings, QObject *parent)
	: QObject(parent), settings(settings)
{
}

QString UpdateManager::repo() const
{
	const QByteArray env = qgetenv("CHIAKI_UPDATE_REPO");
	if(!env.isEmpty())
		return QString::fromUtf8(env);
	return QStringLiteral("TheXyL0X/chiaki-ng");
}

QString UpdateManager::updatesDir() const
{
	QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/updates");
	QDir().mkpath(dir);
	return dir;
}

void UpdateManager::setState(State s)
{
	if(_state == s)
		return;
	_state = s;
	emit stateChanged();
	emit updateAvailableChanged();
}

void UpdateManager::setError(const QString &msg)
{
	_error_string = msg;
	setState(State::Error);
	emit errorOccurred(msg);
}

void UpdateManager::maybeAutoCheck()
{
	if(!settings->GetAutoUpdateCheck())
		return;
	qint64 last = settings->GetUpdateLastCheck();
	qint64 now = QDateTime::currentMSecsSinceEpoch();
	if(last != 0 && now - last < AUTO_CHECK_INTERVAL_MS)
		return;
	settings->SetUpdateLastCheck(now);
	settings->Sync();
	checkForUpdates(false);
}

void UpdateManager::checkForUpdates(bool manual)
{
	manual_check = manual;
	_error_string.clear();
	setState(State::Checking);

	QNetworkRequest req(QUrl(QStringLiteral("https://api.github.com/repos/%1/releases?per_page=30").arg(repo())));
	req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("chiaki-ng-replay-updater/") + QStringLiteral(CHIAKI_VERSION));
	req.setRawHeader("Accept", "application/vnd.github+json");
	QNetworkReply *reply = nam.get(req);
	connect(reply, &QNetworkReply::finished, this, [this, reply]() { handleCheckReply(reply); });
}

void UpdateManager::handleCheckReply(QNetworkReply *reply)
{
	reply->deleteLater();
	if(reply->error() != QNetworkReply::NoError)
	{
		// Rate-limited or offline: don't nag the user on automatic checks.
		if(manual_check || reply->error() != QNetworkReply::ContentAccessDenied)
			setError(tr("Update check failed: %1").arg(reply->errorString()));
		else
			setState(State::Idle);
		return;
	}

	auto doc = QJsonDocument::fromJson(reply->readAll());
	if(!doc.isArray())
	{
		setError(tr("Update check failed: unexpected response from GitHub."));
		return;
	}

	// Tags look like "replay-1.10.1-efe96823" or "v1.11.0-rc2": an optional
	// trailing "-<7-40 hex chars>" is the build commit sha, not part of the version.
	static const QRegularExpression tag_re(QStringLiteral("^(?:replay-|v)(.+?)(?:-([0-9a-f]{7,40}))?$"));

	const QString cur_version = currentVersion();
	const QString cur_sha = currentSha();
	bool seen_current_version = false;

	for(const auto &rv : doc.array())
	{
		const auto obj = rv.toObject();
		if(obj.value(QStringLiteral("draft")).toBool())
			continue;

		Release rel;
		rel.tag = obj.value(QStringLiteral("tag_name")).toString();
		rel.name = obj.value(QStringLiteral("name")).toString();
		rel.url = obj.value(QStringLiteral("html_url")).toString();

		const auto m = tag_re.match(rel.tag);
		if(!m.hasMatch())
			continue;
		rel.version = m.captured(1);
		rel.sha = m.captured(2);

		const int version_cmp = compareVersions(rel.version, cur_version);
		bool newer = version_cmp > 0;
		const bool same_version = version_cmp == 0;
		// Releases are listed newest first: only the first release of the
		// current version can be a rebuild candidate. Older rebuilds of the
		// same version listed after it must not be offered as updates.
		const bool first_same_version = same_version && !seen_current_version;
		if(same_version)
			seen_current_version = true;
		bool rebuild = !newer && first_same_version
			&& !rel.sha.isEmpty() && cur_sha != QStringLiteral("unknown") && !sameCommitSha(rel.sha, cur_sha);
		if(!newer && !rebuild)
			continue;

		for(const auto &av : obj.value(QStringLiteral("assets")).toArray())
		{
			const auto a = av.toObject();
			ReleaseAsset asset;
			asset.name = a.value(QStringLiteral("name")).toString();
			asset.url = a.value(QStringLiteral("browser_download_url")).toString();
			asset.size = a.value(QStringLiteral("size")).toInteger();
			const QString digest = a.value(QStringLiteral("digest")).toString();
			if(digest.startsWith(QStringLiteral("sha256:")))
				asset.sha256 = digest.mid(7).toLower();
			rel.assets.append(asset);
		}

		_latest_release = rel;
		_latest_tag = rel.tag;
		_latest_version = rel.version;
		_release_name = rel.name;
		_release_url = rel.url;
		selectAsset(rel);
		setState(State::UpdateAvailable);
		return;
	}

	setState(State::NoUpdate);
}

void UpdateManager::selectAsset(const Release &release)
{
	_asset_name.clear();
	_asset_sha256.clear();

	const QString arch = QSysInfo::buildCpuArchitecture(); // "x86_64", "arm64", ...
#if defined(Q_OS_LINUX)
	const bool want_x64 = arch == QStringLiteral("x86_64");
	for(const auto &a : release.assets)
	{
		if(!a.name.endsWith(QStringLiteral(".AppImage"), Qt::CaseInsensitive))
			continue;
		const bool a_x64 = a.name.contains(QStringLiteral("x86_64")) || a.name.contains(QStringLiteral("amd64"));
		const bool a_arm = a.name.contains(QStringLiteral("arm64")) || a.name.contains(QStringLiteral("aarch64"));
		if((want_x64 && a_x64) || (!want_x64 && a_arm))
		{
			_asset_name = a.name;
			_asset_sha256 = a.sha256;
			return;
		}
	}
#elif defined(Q_OS_WIN)
	const bool want_x64 = arch == QStringLiteral("x86_64");
	const bool installer_install = isWindowsInstallerInstall();
	for(const auto &a : release.assets)
	{
		const bool a_x64 = a.name.contains(QStringLiteral("x64")) || a.name.contains(QStringLiteral("x86_64"));
		const bool a_arm = a.name.contains(QStringLiteral("arm64")) || a.name.contains(QStringLiteral("aarch64"));
		// Assets that don't advertise an architecture at all (e.g. the Inno Setup
		// installer) are valid for every architecture.
		if(a_x64 || a_arm)
		{
			if(want_x64 ? !a_x64 : !a_arm)
				continue;
		}
		if(installer_install)
		{
			if(a.name.contains(QStringLiteral("installer"), Qt::CaseInsensitive) && a.name.endsWith(QStringLiteral(".exe"), Qt::CaseInsensitive))
			{
				_asset_name = a.name;
				_asset_sha256 = a.sha256;
				return;
			}
		}
		else
		{
			if(a.name.contains(QStringLiteral("portable"), Qt::CaseInsensitive) && a.name.endsWith(QStringLiteral(".zip"), Qt::CaseInsensitive))
			{
				_asset_name = a.name;
				_asset_sha256 = a.sha256;
				return;
			}
		}
	}
#elif defined(Q_OS_MACOS)
	for(const auto &a : release.assets)
	{
		if(!a.name.endsWith(QStringLiteral(".dmg"), Qt::CaseInsensitive))
			continue;
		const bool a_arm = a.name.contains(QStringLiteral("arm64"));
		const bool a_x64 = a.name.contains(QStringLiteral("x86_64")) || a.name.contains(QStringLiteral("universal"));
		if((arch == QStringLiteral("arm64")) == a_arm || a_x64)
		{
			_asset_name = a.name;
			_asset_sha256 = a.sha256;
			return;
		}
	}
#endif
	// No matching asset: leave _asset_name empty; installUpdate() will fall
	// back to opening the release page.
}

bool UpdateManager::isRunningAsAppImage() const
{
	if(qEnvironmentVariableIsSet("APPIMAGE"))
		return true;
	return QCoreApplication::applicationFilePath().endsWith(QStringLiteral(".AppImage"), Qt::CaseInsensitive);
}

bool UpdateManager::isWindowsInstallerInstall() const
{
#ifdef Q_OS_WIN
	// Inno Setup writes an uninstall key per AppId; chiaki-ng's AppId is fixed
	// in scripts/chiaki-ng.iss.
	QSettings reg(QStringLiteral("HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\{A329DCDE-074D-4C82-959A-3CFAC9A26B1F}"), QSettings::NativeFormat);
	if(reg.contains(QStringLiteral("DisplayName")))
		return true;
	// Fallback: scan all uninstall entries for a chiaki display name.
	QSettings all(QStringLiteral("HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall"), QSettings::NativeFormat);
	for(const auto &group : all.childGroups())
	{
		all.beginGroup(group);
		const QString name = all.value(QStringLiteral("DisplayName")).toString();
		all.endGroup();
		if(name.contains(QStringLiteral("chiaki"), Qt::CaseInsensitive))
			return true;
	}
#endif
	return false;
}

void UpdateManager::downloadUpdate()
{
	if(_asset_name.isEmpty())
	{
		setState(State::NotSupported);
		return;
	}

	QString asset_url;
	for(const auto &a : _latest_release.assets)
		if(a.name == _asset_name)
			asset_url = a.url;
	if(asset_url.isEmpty())
	{
		setState(State::NotSupported);
		return;
	}

	_download_path = updatesDir() + QLatin1Char('/') + _asset_name;
	const QString part_path = _download_path + QStringLiteral(".part");

	QFile::remove(part_path);
	QFile::remove(_download_path);

	delete download_file;
	download_file = new QFile(part_path, this);
	if(!download_file->open(QIODevice::WriteOnly))
	{
		setError(tr("Could not create download file: %1").arg(download_file->errorString()));
		return;
	}
	delete download_hash;
	download_hash = new QCryptographicHash(QCryptographicHash::Sha256);

	_downloaded_bytes = 0;
	_total_bytes = 0;
	_download_progress = 0;
	emit downloadProgressChanged();

	QNetworkRequest req{QUrl(asset_url)};
	req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
	req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("chiaki-ng-replay-updater/") + QStringLiteral(CHIAKI_VERSION));

	setState(State::Downloading);
	if(download_reply)
		download_reply->deleteLater();
	download_reply = nam.get(req);

	connect(download_reply, &QNetworkReply::readyRead, this, [this]() {
		if(!download_file || !download_reply)
			return;
		const QByteArray chunk = download_reply->readAll();
		if(!chunk.isEmpty())
		{
			download_file->write(chunk);
			download_hash->addData(chunk);
			_downloaded_bytes += chunk.size();
			if(_total_bytes <= 0)
			{
				qint64 len = download_reply->header(QNetworkRequest::ContentLengthHeader).toLongLong();
				if(len <= 0)
					for(const auto &a : _latest_release.assets)
						if(a.name == _asset_name)
							len = a.size;
				_total_bytes = len;
			}
			_download_progress = _total_bytes > 0 ? (int)(_downloaded_bytes * 100 / _total_bytes) : 0;
			emit downloadProgressChanged();
		}
	});
	connect(download_reply, &QNetworkReply::downloadProgress, this, [this](qint64 received, qint64 total) {
		_downloaded_bytes = received;
		_total_bytes = total > 0 ? total : _total_bytes;
		_download_progress = _total_bytes > 0 ? (int)(received * 100 / _total_bytes) : 0;
		emit downloadProgressChanged();
	});
	connect(download_reply, &QNetworkReply::finished, this, [this]() { finishDownload(); });
}

void UpdateManager::finishDownload()
{
	if(!download_reply)
		return;
	QNetworkReply *reply = download_reply;
	download_reply = nullptr;

	if(reply->error() != QNetworkReply::NoError)
	{
		reply->deleteLater();
		if(download_file)
		{
			download_file->close();
			download_file->remove();
		}
		setError(tr("Download failed: %1").arg(reply->errorString()));
		emit downloadFinished(false);
		return;
	}
	reply->deleteLater();

	// Drain anything left in the socket buffer.
	if(download_file)
	{
		const QByteArray chunk = reply->readAll();
		if(!chunk.isEmpty())
		{
			download_file->write(chunk);
			download_hash->addData(chunk);
			_downloaded_bytes += chunk.size();
		}
		download_file->flush();
		download_file->close();
	}

	// Verify integrity if GitHub gave us a digest.
	if(!_asset_sha256.isEmpty() && download_hash)
	{
		const QString actual = QString::fromLatin1(download_hash->result().toHex());
		if(actual != _asset_sha256)
		{
			if(download_file)
				download_file->remove();
			setError(tr("Downloaded file is corrupted (sha256 mismatch)."));
			emit downloadFinished(false);
			return;
		}
	}

	const QString part_path = _download_path + QStringLiteral(".part");
	if(download_file)
		download_file->rename(_download_path);
	else if(!QFile::rename(part_path, _download_path))
	{
		setError(tr("Could not finalize the downloaded file."));
		emit downloadFinished(false);
		return;
	}

	_download_progress = 100;
	emit downloadProgressChanged();
	setState(State::Downloaded);
	emit downloadFinished(true);
}

bool UpdateManager::installUpdate()
{
	if(_state != State::Downloaded || _download_path.isEmpty() || !QFile::exists(_download_path))
		return false;

#if defined(Q_OS_LINUX)
	if(isRunningAsAppImage())
	{
		// Atomically swap the running AppImage: the current process keeps its
		// open inode, so renaming over it is safe on Linux.
		const QString current = QCoreApplication::applicationFilePath();
		const QString tmp = current + QStringLiteral(".new");
		const QString old = current + QStringLiteral(".old");
		QFile::remove(tmp);
		QFile::remove(old);
		if(!QFile::copy(_download_path, tmp))
		{
			setError(tr("Could not copy the new AppImage next to the current one."));
			return false;
		}
		QFile::setPermissions(tmp,
			QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner |
			QFileDevice::ReadGroup | QFileDevice::ExeGroup |
			QFileDevice::ReadOther | QFileDevice::ExeOther);
		if(!QFile::rename(current, old) || !QFile::rename(tmp, current))
		{
			// Try to roll back so the user isn't left without a binary.
			if(!QFile::exists(current))
				QFile::rename(old, current);
			QFile::remove(tmp);
			setError(tr("Could not replace the AppImage file."));
			return false;
		}
		const QStringList args = QCoreApplication::arguments().mid(1);
		QProcess::startDetached(current, args);
		QCoreApplication::quit();
		return true;
	}
	// Flatpak / distro package / build from source: cannot self-update.
	openReleasePage();
	return true;
#elif defined(Q_OS_WIN)
	if(_asset_name.endsWith(QStringLiteral(".exe"), Qt::CaseInsensitive))
	{
		// Inno Setup installer: run it silently; it handles file replacement.
		QProcess::startDetached(_download_path, { QStringLiteral("/SILENT"), QStringLiteral("/SUPPRESSMSGBOXES"), QStringLiteral("/NORESTART") });
		QCoreApplication::quit();
		return true;
	}
	// Portable zip: extract over the current folder with a detached script
	// that waits for this process to exit first.
	const QString app_dir = QFileInfo(QCoreApplication::applicationFilePath()).absolutePath();
	const QString bat_path = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + QStringLiteral("/chiaki-ng-update.bat");
	const QString app_dir_win = QString(app_dir).replace(QLatin1Char('/'), QLatin1Char('\\'));
	const QString download_win = QString(_download_path).replace(QLatin1Char('/'), QLatin1Char('\\'));
	QString bat = QStringLiteral(
		"@echo off\r\n"
		":waitloop\r\n"
		"tasklist /FI \"IMAGENAME eq chiaki.exe\" 2>NUL | find /I /N \"chiaki.exe\" >NUL\r\n"
		"if not errorlevel 1 (\r\n"
		"  timeout /t 1 /nobreak >NUL\r\n"
		"  goto waitloop\r\n"
		")\r\n"
		"set \"APPDIR=%1\"\r\n"
		"set \"ZIP=%2\"\r\n"
		"set \"TMP=%%TEMP%%\\chiaki-ng-update-extract\"\r\n"
		"rmdir /s /q \"%%TMP%%\" 2>NUL\r\n"
		"mkdir \"%%TMP%%\"\r\n"
		"tar -xf \"%%ZIP%%\" -C \"%%TMP%%\"\r\n"
		"if exist \"%%TMP%%\\chiaki-ng-Win\\chiaki.exe\" (\r\n"
		"  xcopy /E /Y /I \"%%TMP%%\\chiaki-ng-Win\\*\" \"%%APPDIR%%\\\" >NUL\r\n"
		") else (\r\n"
		"  xcopy /E /Y /I \"%%TMP%%\\*\" \"%%APPDIR%%\\\" >NUL\r\n"
		")\r\n"
		"rmdir /s /q \"%%TMP%%\"\r\n"
		"start \"\" \"%%APPDIR%%\\chiaki.exe\"\r\n"
	).arg(app_dir_win, download_win);
	QFile bat_file(bat_path);
	if(!bat_file.open(QIODevice::WriteOnly | QIODevice::Text))
	{
		setError(tr("Could not write the update script."));
		return false;
	}
	bat_file.write(bat.toUtf8());
	bat_file.close();
	QProcess::startDetached(QStringLiteral("cmd.exe"), { QStringLiteral("/c"), bat_path });
	QCoreApplication::quit();
	return true;
#else
	openReleasePage();
	return true;
#endif
}

void UpdateManager::openReleasePage()
{
	QUrl url = _release_url.isEmpty()
		? QUrl(QStringLiteral("https://github.com/%1/releases").arg(repo()))
		: QUrl(_release_url);
	QDesktopServices::openUrl(url);
}

void UpdateManager::dismissUpdate()
{
	settings->SetUpdateLastTag(_latest_tag);
	settings->Sync();
	emit updateAvailableChanged();
}
