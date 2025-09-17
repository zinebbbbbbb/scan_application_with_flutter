import logging
from datetime import timedelta

from django.conf import settings
from django.contrib.auth import authenticate, get_user_model
from django.contrib.auth.hashers import make_password
from django.core.mail import send_mail
from django.db.models import Q
from django.utils import timezone
from rest_framework import generics, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAdminUser, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from django.shortcuts import render
from django.http import HttpResponse

from .models import PasswordResetToken, User
from .serializers import (
    AdminUserDetailSerializer,
    AdminUserListSerializer,
    ForgotPasswordSerializer,
    ResetPasswordSerializer,
    UserDetailsSerializer,
    UserLoginSerializer,
    UserRegistrationSerializer,
    VerifyResetTokenSerializer,
)
from .utils import Utils

logger = logging.getLogger(__name__)
User = get_user_model()


# ============================================================================
# AUTHENTICATION VIEWS
# ============================================================================

class UserRegistrationAPIView(generics.GenericAPIView):
    """User registration endpoint"""
    serializer_class = UserRegistrationSerializer

    def post(self, request):
        serializer = self.serializer_class(data=request.data)
        if serializer.is_valid(raise_exception=True):
            serializer.save()
            return Response(serializer.data, status=status.HTTP_201_CREATED)
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)


class UserLoginAPIView(generics.GenericAPIView):
    """User login endpoint"""
    serializer_class = UserLoginSerializer
    
    def post(self, request):
        serializer = self.serializer_class(data=request.data)
        if serializer.is_valid(raise_exception=True):
            email = request.data.get('email')
            password = request.data.get('password')
            user = authenticate(request, email=email, password=password)
            
            if user is not None:
                tokens = Utils.get_tokens_for_user(user)
                response = {
                    'data': {
                        'id': str(user.id),
                        'email': str(user.email),
                        'name': str(user.name),
                        'is_admin': user.is_staff,
                    },
                    'tokens': tokens
                }
                return Response(response, status=status.HTTP_200_OK)
            
            return Response(
                {'error': 'Email and password did not match'}, 
                status=status.HTTP_400_BAD_REQUEST
            )
        
        return Response(
            {'error': 'Email and password did not match'}, 
            status=status.HTTP_400_BAD_REQUEST
        )


class GetUserDetailsAPIView(generics.GenericAPIView):
    """Get authenticated user details"""
    serializer_class = UserDetailsSerializer
    permission_classes = [IsAuthenticated]
    
    def get(self, request):
        serializer = UserDetailsSerializer(request.user)
        return Response(serializer.data, status=status.HTTP_200_OK)


# ============================================================================
# PASSWORD RESET VIEWS
# ============================================================================

@api_view(['POST'])
@permission_classes([AllowAny])
def forgot_password(request):
    """Send password reset email to user"""
    serializer = ForgotPasswordSerializer(data=request.data)
    
    if not serializer.is_valid():
        return Response({
            'error': 'Invalid email format'
        }, status=status.HTTP_400_BAD_REQUEST)
    
    email = serializer.validated_data['email']
    
    try:
        user = User.objects.get(email=email)
    except User.DoesNotExist:
        # Don't reveal if email exists or not for security
        return Response({
            'success': True,
            'message': 'If an account with this email exists, a reset link has been sent.'
        }, status=status.HTTP_200_OK)
    
    # Invalidate any existing tokens for this user
    PasswordResetToken.objects.filter(user=user, is_used=False).update(is_used=True)
    
    # Create new reset token
    reset_token = PasswordResetToken.objects.create(user=user)
    
    # Send email
    try:
        # Updated URL format for deep linking
        reset_url = f"{settings.FRONTEND_URL}/{reset_token.token}"
        
        subject = 'Password Reset Request'
        message = f"""Hi {user.name or user.email},

You requested a password reset for your account.

Open your Counter Reading app and use this reset code:

{reset_token.token}

This code will expire in 1 hour.

Best regards,
Your App Team"""
        
        send_mail(
            subject=subject,
            message=message,
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[email],
            fail_silently=False,
        )
        
        logger.info(f"Password reset email sent to {email}")
        
        return Response({
            'success': True,
            'message': 'If an account with this email exists, a reset link has been sent.'
        }, status=status.HTTP_200_OK)
        
    except Exception as e:
        logger.error(f"Failed to send password reset email to {email}: {str(e)}")
        return Response({
            'error': 'Failed to send email. Please try again later.'
        }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


@api_view(['POST'])
@permission_classes([AllowAny])
def reset_password(request):
    """Reset user password using valid token"""
    serializer = ResetPasswordSerializer(data=request.data)
    
    if not serializer.is_valid():
        return Response({
            'error': serializer.errors
        }, status=status.HTTP_400_BAD_REQUEST)
    
    # Get validated data including token object
    validated_data = serializer.validated_data
    token_obj = validated_data['token_obj']
    new_password = validated_data['new_password']
    
    try:
        # Update user password
        user = token_obj.user
        user.password = make_password(new_password)
        user.save()
        
        # Mark token as used
        token_obj.is_used = True
        token_obj.save()
        
        logger.info(f"Password reset successful for user {user.email}")
        
        return Response({
            'success': True,
            'message': 'Password has been reset successfully'
        }, status=status.HTTP_200_OK)
        
    except Exception as e:
        logger.error(f"Failed to reset password: {str(e)}")
        return Response({
            'error': 'Failed to reset password. Please try again.'
        }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


@api_view(['GET'])
@permission_classes([AllowAny])
def verify_reset_token(request, token):
    """Verify if reset token is valid and not expired"""
    serializer = VerifyResetTokenSerializer(data={'token': token})
    
    if not serializer.is_valid():
        return Response({
            'error': 'Invalid or expired token'
        }, status=status.HTTP_400_BAD_REQUEST)
    
    try:
        reset_token = PasswordResetToken.objects.get(token=token, is_used=False)
        
        return Response({
            'success': True,
            'message': 'Token is valid',
            'email': reset_token.user.email,
            'user_name': reset_token.user.name
        }, status=status.HTTP_200_OK)
        
    except PasswordResetToken.DoesNotExist:
        return Response({
            'error': 'Invalid token'
        }, status=status.HTTP_400_BAD_REQUEST)


@api_view(['POST'])
@permission_classes([AllowAny])
def check_email_exists(request):
    """
    Check if email exists in system (optional - for better UX)
    Use carefully as it can reveal user information
    """
    serializer = ForgotPasswordSerializer(data=request.data)
    
    if not serializer.is_valid():
        return Response({
            'error': 'Invalid email format'
        }, status=status.HTTP_400_BAD_REQUEST)
    
    email = serializer.validated_data['email']
    exists = User.objects.filter(email=email).exists()
    
    return Response({
        'exists': exists
    }, status=status.HTTP_200_OK)


# ============================================================================
# ADMIN VIEWS
# ============================================================================

class AdminDashboardAPIView(APIView):
    """Admin dashboard with statistics"""
    permission_classes = [IsAuthenticated, IsAdminUser]
    
    def get(self, request):
        total_users = User.objects.count()
        active_users = User.objects.filter(is_active=True).count()
        inactive_users = User.objects.filter(is_active=False).count()
        new_users_today = User.objects.filter(
            date_joined__date=timezone.now().date()
        ).count()
        new_users_week = User.objects.filter(
            date_joined__gte=timezone.now() - timedelta(days=7)
        ).count()
        
        data = {
            'total_users': total_users,
            'active_users': active_users,
            'inactive_users': inactive_users,
            'new_users_today': new_users_today,
            'new_users_week': new_users_week,
            'admin_name': request.user.name,
        }
        return Response(data, status=status.HTTP_200_OK)


class AdminUserListAPIView(generics.ListAPIView):
    """List all users with filtering and search"""
    serializer_class = AdminUserListSerializer
    permission_classes = [IsAuthenticated, IsAdminUser]
    
    def get_queryset(self):
        queryset = User.objects.all().order_by('-date_joined')
        search = self.request.query_params.get('search', None)
        status_filter = self.request.query_params.get('status', None)
        
        if search:
            queryset = queryset.filter(
                Q(email__icontains=search) | 
                Q(name__icontains=search)
            )
        
        if status_filter == 'active':
            queryset = queryset.filter(is_active=True)
        elif status_filter == 'inactive':
            queryset = queryset.filter(is_active=False)
            
        return queryset


class AdminUserDetailApiView(generics.RetrieveUpdateAPIView):
    """Retrieve and update user details"""
    serializer_class = AdminUserDetailSerializer
    permission_classes = [IsAuthenticated, IsAdminUser]
    queryset = User.objects.all()
    lookup_field = 'pk'


class AdminUserDeleteAPIView(generics.DestroyAPIView):
    """Delete a user"""
    permission_classes = [IsAuthenticated, IsAdminUser]
    queryset = User.objects.all()
    lookup_field = 'pk'

    def destroy(self, request, *args, **kwargs):
        user = self.get_object()
        if user.is_superuser:
            return Response(
                {'error': 'Cannot delete superuser'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        user.delete()
        return Response(
            {'message': 'User deleted successfully'}, 
            status=status.HTTP_200_OK
        )


@api_view(['POST'])
@permission_classes([IsAuthenticated, IsAdminUser])
def admin_toggle_user_status(request, user_id):
    """Toggle user active/inactive status"""
    try:
        user = User.objects.get(id=user_id)
        if user.is_superuser:
            return Response(
                {'error': 'Cannot modify superuser status'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        user.is_active = not user.is_active
        user.save()

        return Response({
            'message': f'User {"activated" if user.is_active else "deactivated"} successfully',
            'is_active': user.is_active
        }, status=status.HTTP_200_OK)
       
    except User.DoesNotExist:
        return Response(
            {'error': 'User not found'}, 
            status=status.HTTP_404_NOT_FOUND
        )


@api_view(['POST'])
@permission_classes([IsAuthenticated, IsAdminUser])
def admin_create_user(request):
    """Create a new user"""
    serializer = UserRegistrationSerializer(data=request.data)
    if serializer.is_valid():
        user = serializer.save()
        return Response({
            'message': 'User created successfully',
            'user': AdminUserDetailSerializer(user).data
        }, status=status.HTTP_201_CREATED)
     
    return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)


def app_redirect_view(request, token):
    """Simple page that tries to open the mobile app"""
    html_content = f"""
    <!DOCTYPE html>
    <html>
    <head>
        <title>Open App</title>
        <meta name="viewport" content="width=device-width, initial-scale=1">
    </head>
    <body>
        <div style="text-align: center; padding: 50px; font-family: Arial;">
            <h2>Reset Your Password</h2>
            <p>Token: <strong>{token}</strong></p>
            <p><a href="authapp://reset-password/{token}">Open App</a></p>
            <p>If the link doesn't work, copy the token above and paste it in your app.</p>
        </div>
        <script>
            // Try to open app automatically on mobile
            if (/Android|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent)) {{
                window.location.href = "authapp://reset-password/{token}";
            }}
        </script>
    </body>
    </html>
    """
    return HttpResponse(html_content)