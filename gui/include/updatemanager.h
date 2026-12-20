#pragma once

// SPDX-License-Identifier: LicenseRef-AGPL-3.0-only-OpenSSL

#include "settings.h"

#include <QObject>
#include <QString>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QUrl>
#include <QFile>
#include <QElapsedTimer>

/**
 * Checks the GitHub releases of the configured repository (the Replay fork by
 * default) for a newer build and can download + apply it.
 *
 * Linux:  downloads the matching AppImage and atomically replaces the running
 *         AppImage file, then offers to relaunch. For non-AppImage installs
 *         (Flatpak, distro package, build from source) it just opens the
 *         release page, since those cannot be self-updated.
 * Windows: launches the downloaded Inno Setup installer silently (/SILENT) for
 *         installed copies, or extracts the portable zip next to the running
 *         exe via a detached script for portable copies.
 */
class UpdateManager : public QObject
{
	Q_OBJECT

	public:
		enum class State {
			Idle,
			Checking,
			NoUpdate,
			UpdateAvailable,
			Downloading,
			Downloaded,
			NotSupported, // no matching asset for this platform/install type
			Error
		};
		Q_ENUM(State)

		Q_PROPERTY(State state READ state NOTIFY stateChanged)
		Q_PROPERTY(bool updateAvailable READ updateAvailable NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString latestTag READ latestTag NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString latestVersion READ latestVersion NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString releaseName READ releaseName NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString releaseUrl READ releaseUrl NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString assetName READ assetName NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString assetSha256 READ assetSha256 NOTIFY updateAvailableChanged)
		Q_PROPERTY(QString downloadPath READ downloadPath NOTIFY downloadFinished)
		Q_PROPERTY(int downloadProgress READ downloadProgress NOTIFY downloadProgressChanged) // 0..100
		Q_PROPERTY(qint64 downloadedBytes READ downloadedBytes NOTIFY downloadProgressChanged)
		Q_PROPERTY(qint64 totalBytes READ totalBytes NOTIFY downloadProgressChanged)
		Q_PROPERTY(QString errorString READ errorString NOTIFY errorOccurred)
		Q_PROPERTY(QString repo READ repo CONSTANT)
		Q_PROPERTY(QString currentVersion READ currentVersion CONSTANT)
		Q_PROPERTY(QString currentSha READ currentSha CONSTANT)
		Q_PROPERTY(QString dismissedTag READ dismissedTag NOTIFY updateAvailableChanged)

		UpdateManager(Settings *settings, QObject *parent = nullptr);

		State state() const { return _state; }
		bool updateAvailable() const { return _state == State::UpdateAvailable || _state == State::Downloading || _state == State::Downloaded; }
		QString latestTag() const { return _latest_tag; }
		QString latestVersion() const { return _latest_version; }
		QString releaseName() const { return _release_name; }
		QString releaseUrl() const { return _release_url; }
		QString assetName() const { return _asset_name; }
		QString assetSha256() const { return _asset_sha256; }
		QString downloadPath() const { return _download_path; }
		int downloadProgress() const { return _download_progress; }
		qint64 downloadedBytes() const { return _downloaded_bytes; }
		qint64 totalBytes() const { return _total_bytes; }
		QString errorString() const { return _error_string; }
		QString repo() const;
		QString currentVersion() const { return QStringLiteral(CHIAKI_VERSION); }
		QString currentSha() const { return QStringLiteral(CHIAKI_GIT_SHA); }
		QString dismissedTag() const { return settings->GetUpdateLastTag(); }

		/// Starts an update check if auto-check is enabled and the last check is
		/// older than 24 h. Safe to call at startup; silent unless manual.
		Q_INVOKABLE void maybeAutoCheck();
		/// Queries the releases API. manual=true surfaces errors in the UI.
		Q_INVOKABLE void checkForUpdates(bool manual = false);
		/// Downloads the selected asset to the app data dir, verifying sha256.
		Q_INVOKABLE void downloadUpdate();
		/// Applies the downloaded update (platform dependent) and relaunches.
		Q_INVOKABLE bool installUpdate();
		Q_INVOKABLE void openReleasePage();
		/// Hides the "update available" notification for the current tag.
		Q_INVOKABLE void dismissUpdate();

	signals:
		void stateChanged();
		void updateAvailableChanged();
		void downloadProgressChanged();
		void downloadFinished(bool success);
		void errorOccurred(const QString &message);

	private:
		struct ReleaseAsset {
			QString name;
			QString url;
			qint64 size = 0;
			QString sha256; // from the API digest field, without the "sha256:" prefix
		};
		struct Release {
			QString tag;
			QString version;   // parsed from the tag
			QString sha;       // short commit sha parsed from the tag, may be empty
			QString name;
			QString url;
			QList<ReleaseAsset> assets;
		};

		void setState(State s);
		void setError(const QString &msg);
		void handleCheckReply(QNetworkReply *reply);
		void selectAsset(const Release &release);
		void finishDownload();
		bool isRunningAsAppImage() const;
		bool isWindowsInstallerInstall() const;
		QString updatesDir() const;

		Settings *settings;
		QNetworkAccessManager nam;
		State _state = State::Idle;
		QString _latest_tag;
		QString _latest_version;
		QString _release_name;
		QString _release_url;
		QString _asset_name;
		QString _asset_sha256;
		QString _download_path;
		QString _error_string;
		int _download_progress = 0;
		qint64 _downloaded_bytes = 0;
		qint64 _total_bytes = 0;
		QNetworkReply *download_reply = nullptr;
		QFile *download_file = nullptr;
		class QCryptographicHash *download_hash = nullptr;
		Release _latest_release;
		bool manual_check = false;
		bool download_write_failed = false;
};
