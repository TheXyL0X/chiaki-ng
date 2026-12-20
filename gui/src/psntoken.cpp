#include "psntoken.h"
#include "psnaccountid.h"
#include <qjsonobject.h>
#include "jsonrequester.h"

#include <QObject>
#include <QDateTime>
#include <QDebug>

PSNToken::PSNToken(Settings *settings, QObject *parent)
    : QObject(parent)
    , settings(settings)
{
    basicAuthHeader = JsonRequester::generateBasicAuthHeader(PSNAuth::CLIENT_ID, PSNAuth::CLIENT_SECRET);
}

void PSNToken::InitPsnToken(QString redirectCode) {
    refresh_request = false;
    QString body = QString("grant_type=authorization_code&code=%1&scope=psn:clientapp referenceDataService:countryConfig.read pushNotification:webSocket.desktop.connect sessionManager:remotePlaySession.system.update&redirect_uri=https://remoteplay.dl.playstation.net/remoteplay/redirect&").arg(redirectCode);
    JsonRequester* requester = new JsonRequester(this);
    connect(requester, &JsonRequester::requestFinished, this, &PSNToken::handleAccessTokenResponse);
    connect(requester, &JsonRequester::requestError, this, &PSNToken::handleErrorResponse);
    requester->makePostRequest(PSNAuth::TOKEN_URL, basicAuthHeader, "application/x-www-form-urlencoded", std::move(body));
}

void PSNToken::RefreshPsnToken(QString refreshToken) {
    refresh_request = true;
    QString body = QString("grant_type=refresh_token&refresh_token=%1&scope=psn:clientapp referenceDataService:countryConfig.read pushNotification:webSocket.desktop.connect sessionManager:remotePlaySession.system.update&redirect_uri=https://remoteplay.dl.playstation.net/remoteplay/redirect&").arg(refreshToken);
    JsonRequester* requester = new JsonRequester(this);
    connect(requester, &JsonRequester::requestFinished, this, &PSNToken::handleAccessTokenResponse);
    connect(requester, &JsonRequester::requestError, this, &PSNToken::handleErrorResponse);
    requester->makePostRequest(PSNAuth::TOKEN_URL, basicAuthHeader, "application/x-www-form-urlencoded", std::move(body));
}

void PSNToken::handleAccessTokenResponse(const QString& url, const QJsonDocument& jsonDocument) {
    QJsonObject object = jsonDocument.object();
    QString access_token = object.value("access_token").toString();
    if(access_token.isEmpty()) {
        // Ne jamais ecraser les jetons existants avec une reponse incomplete
        // (200 sans access_token, erreur JSON, ...).
        QString detail = object.value("error").toString();
        const QString description = object.value("error_description").toString();
        if(detail.isEmpty())
            detail = QStringLiteral("missing access_token");
        if(!description.isEmpty())
            detail += QStringLiteral(": ") + description;
        qWarning() << "PSN token response from" << url << "is invalid:" << detail;
        emit PSNTokenError(QString("[E] : Url (%1) returned an invalid token response (%2)").arg(url, detail));
        emit Finished();
        return;
    }
    QString refresh_token = object.value("refresh_token").toString();
    // Certaines reponses de rafraichissement n'incluent pas de nouveau refresh
    // token : conserver celui qui a servi a la demande.
    if(refresh_token.isEmpty() && refresh_request)
        refresh_token = settings->GetPsnRefreshToken();
    QDateTime currentTime = QDateTime::currentDateTime();
    auto secondsLeft = object.value("expires_in").toInt();
    QDateTime expiry = currentTime.addSecs(secondsLeft);
    QString access_token_expiry = expiry.toString(settings->GetTimeFormat());
    settings->SetPsnAuthToken(std::move(access_token));
    settings->SetPsnRefreshToken(std::move(refresh_token));
    settings->SetPsnAuthTokenExpiry(std::move(access_token_expiry));
    emit PSNTokenSuccess();
    emit Finished();
}

void PSNToken::handleErrorResponse(const QString& url, const QString& error, const QNetworkReply::NetworkError& err) {
    emit PSNTokenError(QString("[E] : Url (%1) returned error (%2) with error code (%3)").arg(url).arg(error).arg(err));
    if(err == QNetworkReply::ProtocolInvalidOperationError)
        emit UnauthorizedError();
    emit Finished();
}