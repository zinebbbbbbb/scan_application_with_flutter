from django.contrib import admin
from django.urls import path,include
from rest_framework_simplejwt.views import TokenObtainPairView, TokenRefreshView, TokenVerifyView
from api import views

urlpatterns = [
    path('admin/', admin.site.urls),
     path('api/', include('api.urls')),
     path('verify-reset-token/<uuid:token>/', views.verify_reset_token, name='verify_reset_token'),
     path('reset-password/', views.reset_password, name='reset_password'),
]