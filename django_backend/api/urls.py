# urls.py in your app (this gets included under /api/)
from django.urls import path
from rest_framework_simplejwt.views import TokenVerifyView
from rest_framework_simplejwt.views import TokenRefreshView
from . import views
from rest_framework.routers import DefaultRouter


urlpatterns = [
    path('register/', views.UserRegistrationAPIView.as_view()),
    path('login/', views.UserLoginAPIView.as_view()),
    path('user-details/', views.GetUserDetailsAPIView.as_view()),
    path('verify-token/', TokenVerifyView.as_view()),
    path('token/refresh/', TokenRefreshView.as_view()),
    
    # Use 'admin-panel' instead of 'admin' to avoid Django admin conflict
    path('admin-panel/dashboard/', views.AdminDashboardAPIView.as_view(), name='admin-dashboard'),
    path('admin-panel/users/', views.AdminUserListAPIView.as_view(), name='admin-users-list'),
    path('admin-panel/users/<int:pk>/', views.AdminUserDetailApiView.as_view(), name='admin-user-detail'),
    path('admin-panel/users/<int:pk>/delete/', views.AdminUserDeleteAPIView.as_view(), name='admin-user-delete'),
    path('admin-panel/users/<int:user_id>/toggle-status/', views.admin_toggle_user_status, name='admin-toggle-user-status'),
    path('admin-panel/users/create/', views.admin_create_user, name='admin-create-user'),
    path('forgot-password/', views.forgot_password, name='forgot_password'),
    path('reset-password/', views.reset_password, name='reset_password'),
    path('verify-reset-token/<uuid:token>/', views.verify_reset_token, name='verify_reset_token'),
    path('check-email/', views.check_email_exists, name='check_email_exists'),
    path('app-redirect/<uuid:token>/', views.app_redirect_view, name='app_redirect'),
]



 
